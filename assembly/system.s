# All that asks the kernel for something: the output, the files and the end of the program.
.include "macros.inc"

.set SYS_READ, 0
.set SYS_WRITE, 1
.set SYS_OPEN, 2
.set SYS_CLOSE, 3
.set SYS_FSTAT, 5
.set SYS_EXIT_GROUP, 231
.set EINTR, 4
.set OPEN_FLAGS, 0x80800        # O_RDONLY, O_NONBLOCK so that a pipe does not wait, O_CLOEXEC
.set STAT_MODE, 24
.set OUT_SIZE, 65536
.set PIECE, 131072

.data
.globl v_line
out_fd:     .long 2             # chips writes to standard error until the answer is a yes

.bss
.p2align 6
out_buffer: .skip OUT_SIZE
out_used:   .skip 8
stat:       .skip 144
file_fd:    .skip 8
file_name:  .skip 8             # the last file, for the errors
v_line:     .skip 8             # the line of an error, or 0
piece:      .skip PIECE

# out_text(rdx = text, rcx = length). Keeps all.
fn out_text
    save    rax, rcx, rdx, rsi, rdi
    mov     rsi, rdx
    mov     rdx, rcx
.Lmore:
    test    rdx, rdx
    jz      .Lout_done
    mov     rdi, [out_used]
    mov     ecx, OUT_SIZE
    sub     rcx, rdi
    jnz     .Lroom
    call    flush
    jmp     .Lmore
.Lroom:
    cmp     rcx, rdx
    cmova   rcx, rdx
    add     [out_used], rcx
    sub     rdx, rcx
    add     rdi, offset out_buffer
    rep movsb
    jmp     .Lmore
.Lout_done:
    restore rdi, rsi, rdx, rcx, rax
    ret

# out_name(rdi = text with a 0 at its end). Keeps all.
fn out_name
    save    rax, rcx, rdx, rsi
    call    length
    mov     rdx, rdi
    mov     rcx, rax
    call    out_text
    restore rsi, rdx, rcx, rax
    ret

# length(rdi = text with a 0 at its end) gives the length. Keeps all others.
fn length
    xor     eax, eax
1:  cmp     byte ptr [rdi + rax], 0
    je      2f
    inc     rax
    jmp     1b
2:  ret

# out_number(rax). Keeps all.
fn out_number
    save    rax, rcx, rdx, rsi, rdi
    sub     rsp, 32
    lea     rdi, [rsp + 32]
    mov     ecx, 10
1:  xor     edx, edx
    div     rcx
    add     dl, '0'
    dec     rdi
    mov     [rdi], dl
    test    rax, rax
    jnz     1b
    mov     rdx, rdi
    lea     rcx, [rsp + 32]
    sub     rcx, rdi
    call    out_text
    add     rsp, 32
    restore rdi, rsi, rdx, rcx, rax
    ret

# Writes all that waits. Keeps all.
fn flush
    save    rax, rcx, rdx, rsi, rdi, r11
    mov     esi, offset out_buffer
    mov     rdx, [out_used]
1:  test    rdx, rdx
    jz      3f
    mov     edi, [out_fd]
    mov     eax, SYS_WRITE
    syscall
    test    rax, rax
    js      2f
    add     rsi, rax
    sub     rdx, rax
    jmp     1b
2:  cmp     rax, -EINTR
    je      1b
    cmp     dword ptr [out_fd], 1
    jne     3f
    # An answer that did not reach the reader is not an answer.
    mov     dword ptr [out_fd], 2
    mov     qword ptr [out_used], 0
    say     "chips: standard output: "
    call    out_reason
    mov     edi, 3
    jmp     quit
3:  mov     qword ptr [out_used], 0
    restore r11, rdi, rsi, rdx, rcx, rax
    ret

# From here on, the output is the answer. Keeps all.
fn use_stdout
    call    flush
    mov     dword ptr [out_fd], 1
    ret

# quit(edi = exit code)
fn quit
    call    flush
    mov     eax, SYS_EXIT_GROUP
    syscall

# Makes a write to a closed pipe an error, and not the end of the program.
fn ignore_broken_pipes
    sub     rsp, 32
    mov     qword ptr [rsp], 1          # SIG_IGN
    mov     qword ptr [rsp + 8], 0
    mov     qword ptr [rsp + 16], 0
    mov     qword ptr [rsp + 24], 0
    mov     eax, 13                     # rt_sigaction
    mov     edi, 13                     # SIGPIPE
    mov     rsi, rsp
    xor     edx, edx
    mov     r10d, 8
    syscall
    add     rsp, 32
    ret

# out_reason(rax = the number of an error, below 0)
fn out_reason
    neg     rax
    .macro reason number, text
    cmp     eax, \number
    jne     1f
    say     "\text\n"
    ret
1:
    .endm
    reason  2, "there is no such file"
    reason  5, "the disk or the terminal does not answer"
    reason  6, "there is no such device"
    reason  9, "it is closed"
    reason  13, "you may not read it"
    reason  20, "a part of the path is not a folder"
    reason  28, "there is no space"
    reason  32, "nobody reads it"
    reason  36, "the name is too long"
    reason  40, "too many links"
    say     "the system says error "
    call    out_number
    say     "\n"
    ret

# `<file>: ` or `<file>:<line>: `. Keeps all.
fn out_file_name
    save    rax, rdi
    mov     rdi, [file_name]
    call    out_name
    say     ":"
    mov     rax, [v_line]
    test    rax, rax
    jz      1f
    call    out_number
    say     ":"
1:  say     " "
    restore rdi, rax
    ret

file_error:                             # rax = the number of the error
    call    out_file_name
    call    out_reason
    mov     edi, 3
    jmp     quit

# open_file(rdi = name). Only a regular file, or a link to one.
fn open_file
    mov     [file_name], rdi
    mov     qword ptr [v_line], 0
1:  mov     rdi, [file_name]
    mov     esi, OPEN_FLAGS
    mov     eax, SYS_OPEN
    syscall
    cmp     rax, -EINTR
    je      1b
    test    rax, rax
    js      file_error
    mov     [file_fd], rax
    # This asks the open file, so nobody can put another file there in between.
    mov     edi, eax
    mov     esi, offset stat
    mov     eax, SYS_FSTAT
    syscall
    test    rax, rax
    js      file_error
    mov     eax, [stat + STAT_MODE]
    and     eax, 0xf000
    cmp     eax, 0x8000
    jne     1f
    ret
1:  refuse  "it is not a regular file"

# read_piece(rsi = to, rdx = most bytes) gives the number of bytes, and 0 at the end.
read_piece:
    mov     edi, [file_fd]
    mov     eax, SYS_READ
    syscall
    cmp     rax, -EINTR
    je      read_piece
    test    rax, rax
    js      file_error
    ret

close_file:
    mov     edi, [file_fd]
    mov     eax, SYS_CLOSE
    syscall
    ret

# load(rdi = name, rsi = to, rdx = limit): reads a small file of UTF-8, and gives its size. It stops
# one byte after the limit. The line reader then starts at its first line.
fn load
    save    rbx, r12, r13
    mov     r12, rsi
    lea     r13, [rdx + 1]              # what still fits
    xor     ebx, ebx
    call    open_file
1:  lea     rsi, [r12 + rbx]
    mov     rdx, r13
    sub     rdx, rbx
    jz      2f
    call    read_piece
    add     rbx, rax
    test    rax, rax
    jnz     1b
2:  call    close_file
    cmp     rbx, r13
    je      3f
    mov     rdi, r12
    mov     rsi, rbx
    call    is_utf8
    jz      4f
    mov     [v_at], r12
    lea     rax, [r12 + rbx]
    mov     [v_end], rax
    mov     rax, rbx
    restore r13, r12, rbx
    ret
3:  refuse  "it is too large"
4:  refuse  "it is not UTF-8"

# hash_file(rdi = name, esi = 1 for SHA-512): hashes a file of any size, piece by piece.
fn hash_file
    push    rsi
    call    open_file
    pop     rdi
    call    hash_start
1:  mov     esi, offset piece
    mov     edx, PIECE
    call    read_piece
    test    rax, rax
    jz      2f
    mov     edi, offset piece
    mov     rsi, rax
    call    hash_bytes
    jmp     1b
2:  call    close_file
    jmp     hash_end

.section .note.GNU-stack, "", @progbits
