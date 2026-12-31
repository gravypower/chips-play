/*
 * The machine under the brainfuck program. Brainfuck has one input and one output, so it cannot open a
 * file or end with an exit code. This host does that when the program asks, and it decides nothing: it
 * knows no command, no document, no hash and no signature.
 *
 * `.` with a number below 256 writes that byte. A larger number is a request:
 *
 *   256, 257         the next bytes go to standard output, or to standard error (the start)
 *   258 + code       end with this exit code
 *   2^16 + n         the input is now argument n. Argument 0 is the program.
 *   2^32 + n         the input is now the file with the name in argument n
 *
 * `,` gives 0 at the end of the input, and else the next byte plus 1. After a request for an input, the
 * first `,` says if it is there: 1 for yes. After a 0, the next bytes are the reason.
 */
#define _GNU_SOURCE
#include "host.h"
#include <errno.h>
#include <fcntl.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <unistd.h>

static int arg_count;
static char **args;

static unsigned char input[1 << 16];
static const unsigned char *next = input, *end = input;
static int file = -1;      /* the open file, or -1 */
static int status = -1;    /* the answer to a request that the program did not read yet, or -1 */

static unsigned char output[1 << 16];
static size_t output_size;
static int output_to = 2;

static void flush(void) {
    for (size_t done = 0; done < output_size;) {
        ssize_t n = write(output_to, output + done, output_size - done);
        if (n >= 0) {
            done += (size_t)n;
        } else if (errno != EINTR) {
            /* An answer that did not reach the reader is not an answer. */
            if (output_to == 1) {
                dprintf(2, "chips: %s\n", strerror(errno));
                _exit(3);
            }
            break;
        }
    }
    output_size = 0;
}

static void text(const char *from) {
    next = (const unsigned char *)from;
    end = next + strlen(from);
}

static void open_file(const char *name) {
    struct stat about;
    file = open(name, O_RDONLY | O_NONBLOCK | O_CLOEXEC);
    int bad = file < 0 || fstat(file, &about) != 0;
    status = !bad && S_ISREG(about.st_mode);
    text(bad ? strerror(errno) : status ? "" : "it is not a regular file");
    if (!status && file >= 0) {
        close(file);
        file = -1;
    }
}

void host_out(u64 value) {
    if (value < 256) {
        if (output_size == sizeof output) flush();
        output[output_size++] = (unsigned char)value;
    } else if (value < 258) {
        flush();
        output_to = value == 256 ? 1 : 2;
    } else if (value < 1 << 16) {
        flush();
        _exit((int)value - 258);
    } else {
        if (file >= 0) close(file);
        file = -1;
        u64 n = value >> 32 ? value - ((u64)1 << 32) : value - (1 << 16);
        if (n >= (u64)arg_count) {
            status = 0;
            text("there is no such argument");
        } else if (value >> 32) {
            open_file(args[n]);
        } else {
            status = 1;
            text(args[n]);
        }
    }
}

u64 host_in(void) {
    if (status >= 0) {
        u64 answer = (u64)status;
        status = -1;
        return answer;
    }
    while (next == end && file >= 0) {
        ssize_t n = read(file, input, sizeof input);
        if (n < 0 && errno == EINTR) continue;
        if (n < 0) {
            dprintf(2, "chips: a file stopped in the middle: %s\n", strerror(errno));
            _exit(3);
        }
        if (n == 0) {
            close(file);
            file = -1;
        }
        next = input;
        end = input + n;
    }
    return next == end ? 0 : (u64)*next++ + 1;
}

int main(int count, char **words) {
    signal(SIGPIPE, SIG_IGN); /* so that a write to a closed pipe gives an error, and exit code 3 */
    arg_count = count;
    args = words;
    /* 4 GiB of empty cells. The system gives real memory only to those that the program touches. */
    u64 *tape = mmap(NULL, (size_t)1 << 32, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS | MAP_NORESERVE, -1, 0);
    if (tape == MAP_FAILED) {
        dprintf(2, "chips: no memory\n");
        return 3;
    }
    program(tape);
    flush();
    return 3; /* The program must say its exit code. */
}
