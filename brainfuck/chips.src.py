"""The source of `chips.bf`, in the small language of `compiler.py`. It is not normal Python.

All numbers have 64 bits and no sign, and `m[...]` is the one memory. A text in quotes with one
character is its number. A longer text is the address of its bytes, with a 0 after them.
"""

# Requests to the host. `host.c` says what they mean.
STDOUT = 256
STDERR = 257
EXIT = 258
ARG = 2**16
OPEN = 2**32

MIB = 1024 * 1024

# The memory.
XOR3 = 0  # three tables for all 4096 groups of three hexadecimal digits
CHOOSE = 4096
MOST = 8192
K512 = 12288
START512 = 12400
WORDS = 12420  # the last 16 words of the message
STATE = 12440
BLOCK = 12460
DIGEST = 12600
SIGNED = 12680  # the digest of the signed file
REQ_HEX = 12760
BUILD_HEX = 12840
FIELDS = 12920  # numbers of the curve, 16 cells each
PRODUCT = 13400
S_BITS = 13500
H_BITS = 13800
REMAINDER = 14100
VALUE_AT = 14200  # the six values of evidence: where each one starts, and its length
VALUE_SIZE = 14210
STRINGS = 15000
COMMAND = 20000
TOOL = 160000
VERSION = 300000
PURPOSE = 440000
REQ = 600000
DOC = 1700000  # the evidence or the receipt
SIG = 2800000
BLOB = 3900000
SIGNERS = 5000000
KEY = 6100000
KEYS = 7200000  # four cells for each key
NAMES_AT = 7600000
NAMES_SIZE = 7700000
NAME_AT = 7800000  # the names of `hash-list`
NAME_SIZE = 8900000
ORDER = 10000000
NAMES = 11100000
LIST = 20000000


# Numbers of the two hashes and of the curve. The compiler works them out.
def _constants():
    def root(n, k):  # The whole part of the root of n.
        low, high = 0, n + 1
        while high - low > 1:
            middle = (low + high) // 2
            low, high = (middle, high) if middle**k <= n else (low, middle)
        return low

    primes = [n for n in range(2, 410) if all(n % d for d in range(2, n))]
    k = [root(n << 192, 3) % 2**64 for n in primes[:80]]
    start = [root(n << 128, 2) % 2**64 for n in primes[:8]]
    p = 2**255 - 19
    d = -121665 * pow(121666, -1, p) % p
    i = pow(2, (p - 1) // 4, p)
    y = 4 * pow(5, -1, p) % p
    square = (y * y - 1) * pow(d * y * y + 1, -1, p) % p
    x = pow(square, (p + 3) // 8, p)
    x = x if x * x % p == square else x * i % p
    x = x if x % 2 == 0 else p - x
    parts = lambda n: [n >> 16 * j & 0xFFFF for j in range(16)]
    curve = [x, y, 1, x * y % p, d, 2 * d % p, i]
    order = parts(2**252 + 27742317777372353535851937790883648493)
    return k, start, sum(map(parts, curve), []), order


K512_NUMBERS, START512_NUMBERS, CURVE_NUMBERS, ORDER_NUMBERS = _constants()

# The places in FIELDS. CURVE_NUMBERS fills the first seven.
BASE = FIELDS  # the base point: x, y, z, t
D = FIELDS + 64
D2 = FIELDS + 80
ROOT = FIELDS + 96  # the square root of -1
SUM = FIELDS + 112  # a point
POINT = FIELDS + 176  # the key as a point
T1 = FIELDS + 240
T2 = FIELDS + 256
T3 = FIELDS + 272
T4 = FIELDS + 288
T5 = FIELDS + 304
T6 = FIELDS + 320
T7 = FIELDS + 336
T8 = FIELDS + 352
ONE = FIELDS + 368
ZERO = FIELDS + 384  # nothing writes here
LIMIT = REMAINDER + 20  # the order of the base point


def main():
    global argc, size, line_no, name_arg  # the last file
    global at, end, more, ls, le  # the line reader
    global wide, hn, bs, hl  # the hash
    global id_at, id_size, title_at, title_size
    global text_at, text_size, text_end, key_at, sig_purpose, sig_purpose_size, sig_wide, sig_rs, sig_key
    global signer_count, who, purpose_size, tool_size, version_size, failed
    argc = 1
    while 1:
        out(ARG + argc)
        c = inp()
        if c == 0:
            break
        argc += 1
    argc -= 1  # the words after the name of the program
    if argc == 0:
        say("chips: no command. See 'chips --help'.\n")
        out(EXIT + 2)
    load_arg(1, COMMAND)
    n = size
    if same(COMMAND, n, "--help"):
        out(STDOUT)
        say("Usage: chips <command> [arguments]\n\nCommands of this build:\n")
        k = 1
        while k <= 8:
            say("  ")
            usage(k)
            k += 1
        out(EXIT)
    if same(COMMAND, n, "--version"):
        out(STDOUT)
        say("chips 0.0.0\n")
        out(EXIT)
    k = command_number(n)
    if k == 0:
        say("chips: this build has no command '")
        show(COMMAND, n)
        say("'. See 'chips --help'.\n")
        out(EXIT + 2)
    if argc == 2:
        load_arg(2, COMMAND)
        if same(COMMAND, size, "--help"):
            out(STDOUT)
            say("Usage: ")
            usage(k)
            out(EXIT)
    argc -= 1
    good = argc == 1  # hash and read
    if k == 2:
        good = argc > 0
    if k == 3:
        good = argc == 4
        if good:
            load_arg(5, PURPOSE)
            purpose_size = size
            good = size > 0
    if k == 5 or k == 8:
        good = argc == 5
    if k == 6 or k == 7:
        good = argc == 3
    if not good:
        wrong_words(k)
    tables()
    if k == 1:
        hash_file(2, 0)
        hex_digest(BUILD_HEX)
        out(STDOUT)
        show(BUILD_HEX, 64)
        say("\n")
    if k == 2:
        hash_list()
    if k == 3:
        verify()
    if k == 4:
        read_requirement(2)
        out(STDOUT)
        show(id_at, id_size)
        say("  ")
        show(title_at, title_size)
        say("\n")
    if k == 5:
        evidence()
    if k == 6:
        receipt()
    if k == 7:
        verify_receipt()
    if k == 8:
        check()
    out(EXIT)


def command_number(n):
    if same(COMMAND, n, "hash"):
        return 1
    if same(COMMAND, n, "hash-list"):
        return 2
    if same(COMMAND, n, "verify"):
        return 3
    if same(COMMAND, n, "read"):
        return 4
    if same(COMMAND, n, "evidence"):
        return 5
    if same(COMMAND, n, "receipt"):
        return 6
    if same(COMMAND, n, "verify-receipt"):
        return 7
    if same(COMMAND, n, "check"):
        return 8
    return 0


def usage(k):
    say("chips ")
    if k == 1:
        say("hash <file>")
    if k == 2:
        say("hash-list <file>...")
    if k == 3:
        say("verify <file> <signature> <signers> <purpose>")
    if k == 4:
        say("read <file>")
    if k == 5:
        say("evidence <requirement> <build> <verdict> <tool> <tool-version>")
    if k == 6:
        say("receipt <requirement> <build> <evidence>")
    if k == 7:
        say("verify-receipt <receipt> <signature> <signers>")
    if k == 8:
        say("check <requirement> <build> <receipt> <signature> <signers>")
    say("\n")


def wrong_words(k):
    say("Usage: ")
    usage(k)
    out(EXIT + 2)


# Texts


def show(a, n):
    n += a
    while a < n:
        out(m[a])
        a += 1


def starts(a, n, text):
    """The length of the text when these bytes start with it, and else 0."""
    i = 0
    good = 1
    while m[text + i] and good:
        good = i < n and m[a + i] == m[text + i]
        i += 1
    return i * good


def same(a, n, text):
    k = starts(a, n, text)
    return k == n and n > 0


def equal(a, n, b, k):
    good = n == k
    i = 0
    while good and i < n:
        good = m[a + i] == m[b + i]
        i += 1
    return good


def load_arg(k, to):
    out(ARG + k)
    size = inp()
    size = 0
    c = inp()
    while c:
        m[to + size] = c - 1
        size += 1
        c = inp()


def bad_utf8(a, n):
    n += a
    need = 0
    bad = 0
    low = 128
    high = 191
    while a < n:
        c = m[a]
        if need:
            if c < low or c > high:
                bad = 1
            low = 128
            high = 191
            need -= 1
        elif c > 127:
            if c < 194 or c > 244:
                bad = 1
            need = 1
            if c > 223:
                need = 2
            if c > 239:
                need = 3
            if c == 224:
                low = 160
            if c == 237:
                high = 159
            if c == 240:
                low = 144
            if c == 244:
                high = 143
        a += 1
    return bad or need


# Files. Each error is `<file>: <reason>` or `<file>:<line>: <reason>`, and then the exit code is 3.


def wrong_file():
    """The start of an error about the last file. It leaves the reason and the exit to the caller."""
    out(ARG + name_arg)
    c = inp()
    c = inp()
    while c:
        out(c - 1)
        c = inp()
    say(":")
    if line_no:
        show_number(line_no)
        say(":")
    say(" ")


def show_number(n):
    power = 1
    while power * 10 <= n:
        power *= 10
    while power:
        d = n
        if power > 1:
            d = n // power
        out(d % 10 + '0')
        if power > 1:
            power //= 10
        else:
            power = 0


def open_file(k):
    name_arg = k
    line_no = 0
    out(OPEN + k)
    c = inp()
    if c == 0:
        # The reason comes first, because wrong_file takes the input for the name.
        size = 0
        c = inp()
        while c:
            m[COMMAND + size] = c - 1
            size += 1
            c = inp()
        wrong_file()
        show(COMMAND, size)
        say("\n")
        out(EXIT + 3)


def load(k, to, limit):
    """Reads a small file of UTF-8. The size and the UTF-8 come before chips reads a line."""
    open_file(k)
    size = 0
    c = inp()
    while c and size <= limit:
        m[to + size] = c - 1
        size += 1
        c = inp()
    if size > limit:
        wrong_file()
        say("it is too large\n")
        out(EXIT + 3)
    if bad_utf8(to, size):
        wrong_file()
        say("it is not UTF-8\n")
        out(EXIT + 3)
    at = to
    end = to + size


def next_line():
    """The next line is from `ls` to `le`. `more` is 0 when there is none."""
    more = at < end
    if more:
        line_no += 1
        ls = at
        while at < end and m[at] != '\n':
            at += 1
        le = at
        if at < end:
            at += 1
            if le > ls and m[le - 1] == '\r':
                le -= 1


# Hashes


def tables():
    a = 0
    while a < 4096:
        x = a // 256
        y = a // 16 % 16
        z = a % 16
        bit = 1
        while bit < 16:
            i = x % 2
            j = y % 2
            k = z % 2
            m[XOR3 + a] += (i + j + k) % 2 * bit
            if i:
                m[CHOOSE + a] += j * bit
            else:
                m[CHOOSE + a] += k * bit
            m[MOST + a] += (i + j + k) // 2 * bit
            x //= 2
            y //= 2
            z //= 2
            bit *= 2
        a += 1
    table(K512, K512_NUMBERS)
    table(START512, START512_NUMBERS)


def hash_start(is_wide):
    """SHA-512 when it is wide, and else SHA-256."""
    global r1, r2, r3, r4, r5, r6, r7, r8, r9, r10, r11, r12
    global l1, l2, l3, l4, l5, l6, l7, l8, l9, l10, l11, l12, digits
    wide = is_wide
    hn = 0
    hl = 0
    i = 0
    # To turn a word to the right, divide it by 2^n and add the lost bits at the top.
    if wide:
        bs = 128
        digits = 16
        r1 = 2**14; l1 = 2**50; r2 = 2**18; l2 = 2**46; r3 = 2**41; l3 = 2**23
        r4 = 2**28; l4 = 2**36; r5 = 2**34; l5 = 2**30; r6 = 2**39; l6 = 2**25
        r7 = 2**1; l7 = 2**63; r8 = 2**8; l8 = 2**56; r9 = 2**7
        r10 = 2**19; l10 = 2**45; r11 = 2**61; l11 = 2**3; r12 = 2**6
        while i < 8:
            m[STATE + i] = m[START512 + i]
            i += 1
    else:
        bs = 64
        digits = 8
        r1 = 2**6; l1 = 2**26; r2 = 2**11; l2 = 2**21; r3 = 2**25; l3 = 2**7
        r4 = 2**2; l4 = 2**30; r5 = 2**13; l5 = 2**19; r6 = 2**22; l6 = 2**10
        r7 = 2**7; l7 = 2**25; r8 = 2**18; l8 = 2**14; r9 = 2**3
        r10 = 2**17; l10 = 2**15; r11 = 2**19; l11 = 2**13; r12 = 2**10
        # The numbers of SHA-256 are the first halves of those of SHA-512.
        while i < 8:
            m[STATE + i] = m[START512 + i] // 2**32
            i += 1


@inline
def mix(where, x, y, z):
    """Takes three words digit by digit, and finds each new digit in a table."""
    r = 0
    s = 1
    i = digits
    while i:
        r += m[where + x % 16 * 256 + y % 16 * 16 + z % 16] * s
        x //= 16
        y //= 16
        z //= 16
        s *= 16
        i -= 1
    return r


def hash_block():
    """One block of SHA-256 or SHA-512."""
    a = m[STATE]
    b = m[STATE + 1]
    c = m[STATE + 2]
    d = m[STATE + 3]
    e = m[STATE + 4]
    f = m[STATE + 5]
    g = m[STATE + 6]
    h = m[STATE + 7]
    i = 0
    j = BLOCK
    rounds = 64 + 16 * wide
    word = bs // 16
    while i < rounds:
        w = 0
        if i < 16:
            k = word
            while k:
                w = w * 256 + m[j]
                j += 1
                k -= 1
        else:
            w = m[WORDS + i % 16] + m[WORDS + (i + 9) % 16]
            t = m[WORDS + (i + 1) % 16]
            w += mix(XOR3, t // r7 + t * l7, t // r8 + t * l8, t // r9)
            t = m[WORDS + (i + 14) % 16]
            w += mix(XOR3, t // r10 + t * l10, t // r11 + t * l11, t // r12)
            if not wide:
                w %= 2**32
        m[WORDS + i % 16] = w
        t = m[K512 + i]
        if not wide:
            t //= 2**32
        t += h + w
        t += mix(XOR3, e // r1 + e * l1, e // r2 + e * l2, e // r3 + e * l3)
        t += mix(CHOOSE, e, f, g)
        h = g
        g = f
        f = e
        e = d + t
        t += mix(XOR3, a // r4 + a * l4, a // r5 + a * l5, a // r6 + a * l6)
        t += mix(MOST, a, b, c)
        d = c
        c = b
        b = a
        a = t
        if not wide:
            a %= 2**32
            e %= 2**32
        i += 1
    m[STATE] += a
    m[STATE + 1] += b
    m[STATE + 2] += c
    m[STATE + 3] += d
    m[STATE + 4] += e
    m[STATE + 5] += f
    m[STATE + 6] += g
    m[STATE + 7] += h
    if not wide:
        i = 0
        while i < 8:
            m[STATE + i] = m[STATE + i] % 2**32
            i += 1
    hn = 0


def hash_bytes(a, n):
    n += a
    while a < n:
        while a < n and hn < bs:
            m[BLOCK + hn] = m[a]
            hn += 1
            hl += 1
            a += 1
        if hn == bs:
            hash_block()


def hash_text(a, n):
    """A text of the SSH format: its length in four bytes, and its bytes."""
    m[REMAINDER + 60] = n // 2**24
    m[REMAINDER + 61] = n // 2**16 % 256
    m[REMAINDER + 62] = n // 256 % 256
    m[REMAINDER + 63] = n % 256
    hash_bytes(REMAINDER + 60, 4)
    hash_bytes(a, n)


def hash_end():
    """The bytes go to DIGEST."""
    m[BLOCK + hn] = 128
    hn += 1
    if hn > bs - bs // 8:
        while hn < bs:
            m[BLOCK + hn] = 0
            hn += 1
        hash_block()
    while hn < bs:
        m[BLOCK + hn] = 0
        hn += 1
    n = hl * 8
    i = 8
    while i:
        i -= 1
        m[BLOCK + bs - 8 + i] = n % 256
        n //= 256
    hash_block()
    i = 0
    word = bs // 16
    while i < 8:
        x = m[STATE + i]
        j = word
        while j:
            j -= 1
            m[DIGEST + i * word + j] = x % 256
            x //= 256
        i += 1


def hash_file(k, is_wide):
    """Hashes a file of any size. Only one block of it is in the memory."""
    open_file(k)
    hash_start(is_wide)
    c = inp()
    while c:
        while c and hn < bs:
            m[BLOCK + hn] = c - 1
            hn += 1
            hl += 1
            c = inp()
        if hn == bs:
            hash_block()
    hash_end()


def hex_digest(to):
    """The fingerprint: the 32 bytes in DIGEST as 64 characters."""
    i = 0
    while i < 64:
        d = m[DIGEST + i // 2]
        if i % 2:
            d %= 16
        else:
            d //= 16
        if d > 9:
            d += 'a' - '0' - 10
        m[to + i] = d + '0'
        i += 1


def hash_list():
    count = argc
    a = NAMES
    i = 0
    while i < count:
        load_arg(i + 2, a)
        m[NAME_AT + i] = a
        m[NAME_SIZE + i] = size
        bad = size == 0
        j = a
        a += size
        while j < a:
            c = m[j]
            if c == '\n' or c == '\r' or c == '\\':
                bad = 1
            j += 1
        if bad:
            say("chips: a name is empty, or has a line end or a '\\' in it\n")
            wrong_words(2)
        if bad_utf8(a - size, size):
            say("chips: a name is not UTF-8\n")
            wrong_words(2)
        # Put it in its place in the order of the bytes.
        j = i
        while j:
            x = m[ORDER + j - 1]
            c = compare(x, i)
            if c == 1:
                say("chips: a name is there two times\n")
                wrong_words(2)
            if c == 0:
                break
            m[ORDER + j] = x
            j -= 1
        m[ORDER + j] = i
        i += 1
    i = 0
    a = LIST
    while i < count:
        j = m[ORDER + i]
        hash_file(j + 2, 0)
        hex_digest(a)
        m[a + 64] = ' '
        m[a + 65] = ' '
        a += 66
        x = m[NAME_AT + j]
        c = x + m[NAME_SIZE + j]
        while x < c:
            m[a] = m[x]
            a += 1
            x += 1
        m[a] = '\n'
        a += 1
        i += 1
    hash_start(0)
    hash_bytes(LIST, a - LIST)
    hash_end()
    hex_digest(BUILD_HEX)
    out(STDOUT)
    show(BUILD_HEX, 64)
    say("\n")


def compare(x, y):
    """Two names: 0 when x is before y, 1 when they are the same, and 2 when x is after y."""
    a = m[NAME_AT + x]
    b = m[NAME_AT + y]
    i = 0
    n = m[NAME_SIZE + x]
    k = m[NAME_SIZE + y]
    while i < n and i < k and m[a + i] == m[b + i]:
        i += 1
    if i == n and i == k:
        return 1
    if i == n:
        return 0
    if i == k:
        return 2
    return (m[a + i] > m[b + i]) * 2


# Requirements


def fault(a, n):
    """Why a text cannot be a title, a tool or a version. 0 when it can."""
    if n == 0:
        return 1
    c = m[a]
    if c == ' ' or m[a + n - 1] == ' ' or m[a + n - 1] == ':':
        return 2
    i = 0
    text = "-?:,[]{}#&*!|>'\"%@`"
    bad = 0
    while m[text + i]:
        if m[text + i] == c:
            bad = 3
        i += 1
    if bad:
        return bad
    n += a
    before = 0
    while a < n:
        c = m[a]
        if c < 32 or c == 127:
            bad = 4
        if before == ':' and c == ' ' or before == ' ' and c == '#':
            bad = 5
        # The text is UTF-8, so the other bytes of a character are there.
        if c == 194:
            if m[a + 1] < 160:
                bad = 4
        if c == 226:
            if m[a + 1] == 128 and (m[a + 2] == 168 or m[a + 2] == 169):
                bad = 4
        if c == 239:
            if m[a + 1] == 187 and m[a + 2] == 191 or m[a + 1] == 191 and m[a + 2] >= 190:
                bad = 4
        before = c
        a += 1
    return bad


def say_fault(k):
    if k == 1:
        say("it is empty")
    if k == 2:
        say("it starts with a space, or ends with a space or a ':'")
    if k == 3:
        say("it starts with a character that has a meaning in YAML")
    if k == 4:
        say("it has a control character or a line end in it")
    if k == 5:
        say("it has a ':' before a space or a '#' after one")
    say("\n")


def is_id(a, n):
    if not starts(a, n, "RQ-"):
        return 0
    n += a
    a += 3
    good = 1
    hyphen = 1
    while a < n:
        c = m[a]
        if c == '-':
            if hyphen:
                good = 0
            hyphen = 1
        else:
            hyphen = 0
            if not ('a' <= c <= 'z' or '0' <= c <= '9'):
                good = 0
        a += 1
    return good and not hyphen


def read_requirement(k):
    """The id, the title, and the fingerprint in REQ_HEX. All come from the same bytes."""
    load(k, REQ, MIB)
    next_line()
    if not whole_line("---") or not more:
        line_no = 1
        wrong_file()
        say("the first line is not '---'\n")
        out(EXIT + 3)
    id_size = 0
    title_size = 0
    while 1:
        next_line()
        if not more:
            line_no = 0
            wrong_file()
            say("the header has no last line '---'\n")
            out(EXIT + 3)
        if whole_line("---"):
            break
        if starts(ls, le - ls, "id: "):
            if id_size:
                wrong_file()
                say("this is a second id\n")
                out(EXIT + 3)
            id_at = ls + 4
            id_size = le - id_at
            if not is_id(id_at, id_size):
                wrong_file()
                say("the id is not 'RQ-' and words of a-z and 0-9 with one '-' between them\n")
                out(EXIT + 3)
        else:
            if not starts(ls, le - ls, "title: "):
                wrong_file()
                say("this is not 'id: <id>', 'title: <title>' or '---'\n")
                out(EXIT + 3)
            if title_size:
                wrong_file()
                say("this is a second title\n")
                out(EXIT + 3)
            title_at = ls + 7
            title_size = le - title_at
            c = fault(title_at, title_size)
            if c:
                wrong_file()
                say("the title is wrong: ")
                say_fault(c)
                out(EXIT + 3)
    line_no = 0
    if id_size == 0:
        wrong_file()
        say("the header has no id\n")
        out(EXIT + 3)
    if title_size == 0:
        wrong_file()
        say("the header has no title\n")
        out(EXIT + 3)
    good = 0
    while at < end and not good:
        c = m[at]
        good = not (c == ' ' or c == '\t' or c == '\r' or c == '\n')
        at += 1
    if not good:
        wrong_file()
        say("there is no text after the header\n")
        out(EXIT + 3)
    hash_start(0)
    hash_bytes(REQ, size)
    hash_end()
    hex_digest(REQ_HEX)


def whole_line(text):
    return same(ls, le - ls, text)


# Evidence and receipts


def value_name(k):
    if k == 0:
        return "requirement"
    if k == 1:
        return "requirement-sha256"
    if k == 2:
        return "build-sha256"
    if k == 3:
        return "verdict"
    if k == 4:
        return "tool"
    return "tool-version"


def is_fingerprint(a, n):
    good = n == 64
    n += a
    while a < n:
        c = m[a]
        if not ('0' <= c <= '9' or 'a' <= c <= 'f'):
            good = 0
        a += 1
    return good


def read_values(is_receipt):
    """The six lines, from `at` to `end`. `failed` says if the verdict is `fail`."""
    k = 0
    while k < 6:
        line_no += 1
        name = value_name(k)
        n = starts(at, end - at, name)
        good = n > 0
        if good:
            good = at + n + 2 < end and m[at + n] == ':' and m[at + n + 1] == ' '
        a = at + n + 2
        n = a
        while n < end and m[n] != '\n':
            n += 1
        if n >= end:
            good = 0
        at = n + 1
        n -= a
        if good:
            if k == 0:
                good = is_id(a, n)
            if k == 1 or k == 2:
                good = is_fingerprint(a, n)
            if k == 3:
                failed = same(a, n, "fail")
                if failed:
                    good = not is_receipt
                else:
                    good = same(a, n, "pass")
            if k > 3:
                good = fault(a, n)
                good = not good
        if not good:
            wrong_file()
            say("this is not a good line '")
            while m[name]:
                out(m[name])
                name += 1
            say(": <value>'\n")
            out(EXIT + 3)
        m[VALUE_AT + k] = a
        m[VALUE_SIZE + k] = n
        k += 1
    if at < end:
        line_no += 1
        wrong_file()
        say("there is text after the last line\n")
        out(EXIT + 3)


def read_receipt(k):
    load(k, DOC, MIB + 11)
    n = starts(DOC, size, "receipt: 1\n")
    line_no = 1
    if n == 0:
        wrong_file()
        say("this is not the line 'receipt: 1'\n")
        out(EXIT + 3)
    at += n
    read_values(1)


def plain_arg(k, to):
    """A tool or a version from the command line."""
    load_arg(k, to)
    c = bad_utf8(to, size)
    if c:
        c = 4
    else:
        c = fault(to, size)
    if c:
        say("tool")
        if k == 6:
            say("-version")
        say(": ")
        say_fault(c)
        out(EXIT + 2)


def evidence():
    load_arg(4, COMMAND)
    failed = same(COMMAND, size, "fail")
    if not failed:
        if not same(COMMAND, size, "pass"):
            say("verdict: it is not 'pass' or 'fail'\n")
            out(EXIT + 2)
    plain_arg(5, TOOL)
    tool_size = size
    plain_arg(6, VERSION)
    version_size = size
    read_requirement(2)
    hash_file(3, 0)
    hex_digest(BUILD_HEX)
    out(STDOUT)
    say("requirement: ")
    show(id_at, id_size)
    say("\nrequirement-sha256: ")
    show(REQ_HEX, 64)
    say("\nbuild-sha256: ")
    show(BUILD_HEX, 64)
    if failed:
        say("\nverdict: fail\ntool: ")
    else:
        say("\nverdict: pass\ntool: ")
    show(TOOL, tool_size)
    say("\ntool-version: ")
    show(VERSION, version_size)
    say("\n")


def disagreements():
    """Says each point where the evidence and the files do not agree, and counts them."""
    n = 0
    good = equal(id_at, id_size, m[VALUE_AT], m[VALUE_SIZE])
    if good:
        good = equal(REQ_HEX, 64, m[VALUE_AT + 1], 64)
    if not good:
        say("requirement: this is another requirement\n")
        n = 1
    if not equal(BUILD_HEX, 64, m[VALUE_AT + 2], 64):
        say("build: this is another build\n")
        n += 1
    return n


def receipt():
    read_requirement(2)
    load(4, DOC, MIB)
    n = size
    read_values(0)
    hash_file(3, 0)
    hex_digest(BUILD_HEX)
    no = disagreements()
    if failed:
        say("verdict: the evidence says 'fail'\n")
        no += 1
    if no:
        out(EXIT + 1)
    out(STDOUT)
    say("receipt: 1\n")
    show(DOC, n)


# Signatures


def from_base64(a, n, to):
    """The number of bytes, or 0 when the base64 is wrong. It has only one form for the same bytes."""
    bad = n % 4 > 0 or n == 0
    size = 0
    n += a
    if not bad and m[n - 1] == '=':
        n -= 1
        if m[n - 1] == '=':
            n -= 1
    bits = 0
    count = 0
    while a < n:
        c = m[a]
        if 'A' <= c <= 'Z':
            c -= 'A'
        elif 'a' <= c <= 'z':
            c -= 'a' - 26
        elif '0' <= c <= '9':
            c += 52 - '0'
        elif c == '+':
            c = 62
        elif c == '/':
            c = 63
        else:
            bad = 1
        bits = bits * 64 + c
        count += 6
        if count == 12:
            m[to + size] = bits // 16
            bits %= 16
        if count == 10:
            m[to + size] = bits // 4
            bits %= 4
        if count == 8:
            m[to + size] = bits
            bits = 0
        if count > 6:
            count -= 8
            size += 1
        a += 1
    if bad or bits:
        return 0
    return size


def wrong_signature():
    wrong_file()
    say("this is not one clear signature or key of the type ssh-ed25519\n")
    out(EXIT + 3)


def take_text():
    """Takes a text of the SSH format from `text_end`: its length in four bytes, and its bytes."""
    text_at += text_size
    if text_at + 4 > text_end:
        wrong_signature()
    text_size = ((m[text_at] * 256 + m[text_at + 1]) * 256 + m[text_at + 2]) * 256 + m[text_at + 3]
    text_at += 4
    if text_at + text_size > text_end:
        wrong_signature()


def take_pair(n):
    """Two texts, `ssh-ed25519` and n bytes, that fill all of the last text. It gives the n bytes."""
    text_end = text_at + text_size
    text_size = 0
    take_text()
    if not same(text_at, text_size, "ssh-ed25519"):
        wrong_signature()
    take_text()
    if text_size != n or text_at + n != text_end:
        wrong_signature()
    return text_at


def read_signature(k):
    load(k, SIG, MIB)
    next_line()
    if not whole_line("-----BEGIN SSH SIGNATURE-----") or not more:
        line_no = 0
        wrong_signature()
    a = SIG  # The base64 moves to the start, with no line ends.
    while 1:
        next_line()
        if not more or le == ls:
            line_no = 0
            wrong_signature()
        if whole_line("-----END SSH SIGNATURE-----"):
            break
        i = ls
        while i < le:
            m[a] = m[i]
            a += 1
            i += 1
    line_no = 0
    n = from_base64(SIG, a - SIG, BLOB)
    if at < end or n < 10:
        wrong_signature()
    good = starts(BLOB, n, "SSHSIG")
    if not good or m[BLOB + 6] or m[BLOB + 7] or m[BLOB + 8] or m[BLOB + 9] != 1:
        wrong_signature()
    text_at = BLOB + 10
    text_size = 0
    text_end = BLOB + n
    take_text()
    sig_key = text_at
    i = text_at + text_size
    sig_key = take_pair(32)
    text_at = i
    text_size = 0
    text_end = BLOB + n
    take_text()
    sig_purpose = text_at
    sig_purpose_size = text_size
    take_text()
    if text_size:
        wrong_signature()
    take_text()
    sig_wide = same(text_at, text_size, "sha512")
    if not sig_wide:
        if not same(text_at, text_size, "sha256"):
            wrong_signature()
    take_text()
    if text_at + text_size != text_end:
        wrong_signature()
    sig_rs = take_pair(64)


def next_word():
    """The next word of the line is from `ls` to the result. Then `ls` must go on from there."""
    while ls < le and (m[ls] == ' ' or m[ls] == '\t'):
        ls += 1
    i = ls
    while i < le and m[i] != ' ' and m[i] != '\t':
        i += 1
    return i


def pack_key(a, to):
    """The 32 bytes of a key as four numbers."""
    i = 0
    while i < 4:
        x = 0
        j = 8
        while j:
            x = x * 256 + m[a]
            a += 1
            j -= 1
        m[to + i] = x
        i += 1


def find_key(a):
    """The number of the key in the list, or how many are in the list when it is not there."""
    i = 0
    found = signer_count
    while i < signer_count:
        j = KEYS + 4 * i
        if m[a] == m[j]:
            if m[a + 1] == m[j + 1] and m[a + 2] == m[j + 2] and m[a + 3] == m[j + 3]:
                found = i
        i += 1
    return found


def read_signers(k):
    load(k, SIGNERS, MIB)
    signer_count = 0
    while 1:
        next_line()
        if not more:
            break
        i = next_word()
        if ls < i and m[ls] != '#':
            m[NAMES_AT + signer_count] = ls
            m[NAMES_SIZE + signer_count] = i - ls
            bad = 0
            while ls < i:
                c = m[ls]
                if not ('a' <= c <= 'z' or 'A' <= c <= 'Z' or '0' <= c <= '9' or c == '.' or c == '_' or c == '-' or c == '+' or c == '@'):
                    bad = 1
                ls += 1
            if bad:
                wrong_file()
                say("the name has a character that a name cannot have\n")
                out(EXIT + 3)
            i = next_word()
            if not same(ls, i - ls, "ssh-ed25519"):
                wrong_file()
                say("the word after the name is not ssh-ed25519\n")
                out(EXIT + 3)
            ls = i
            i = next_word()
            text_at = KEY
            text_size = from_base64(ls, i - ls, KEY)
            a = take_pair(32)
            i = KEYS + 4 * signer_count
            pack_key(a, i)
            if find_key(i) < signer_count:
                wrong_file()
                say("this key is there two times\n")
                out(EXIT + 3)
            signer_count += 1


def signature_fault(purpose, n):
    """The one place that says yes to a signature. The hash of the file is in DIGEST.

    0 is a yes, and then `who` is the number of the signer. A larger number is the reason for a no.
    """
    if not equal(purpose, n, sig_purpose, sig_purpose_size):
        return 1
    pack_key(sig_key, KEYS + 4 * signer_count)
    who = find_key(KEYS + 4 * signer_count)
    if who == signer_count:
        return 2
    n = 32 + 32 * sig_wide
    i = 0
    while i < n:
        m[SIGNED + i] = m[DIGEST + i]
        i += 1
    # SHA-512 of the first half of the signature, the key and the signed bytes.
    hash_start(1)
    hash_bytes(sig_rs, 32)
    hash_bytes(sig_key, 32)
    hash_bytes("SSHSIG", 6)
    hash_text(sig_purpose, sig_purpose_size)
    hash_text(0, 0)
    if sig_wide:
        hash_text("sha512", 6)
    else:
        hash_text("sha256", 6)
    hash_text(SIGNED, n)
    hash_end()
    if good_signature():
        return 0
    return 3


def say_signature_fault(k):
    if k == 1:
        say("the signature is for another purpose\n")
    if k == 2:
        say("the key of the signature is not in the list of signers\n")
    if k == 3:
        say("the signature is not good for these bytes\n")


def show_signer():
    show(m[NAMES_AT + who], m[NAMES_SIZE + who])
    say("\n")


def verify():
    read_signature(3)
    read_signers(4)
    hash_file(2, sig_wide)
    k = signature_fault(PURPOSE, purpose_size)
    if k:
        say("chips: ")
        say_signature_fault(k)
        out(EXIT + 1)
    out(STDOUT)
    show_signer()


def receipt_fault(n):
    hash_start(sig_wide)
    hash_bytes(DOC, n)
    hash_end()
    return signature_fault("chips-receipt", 13)


def show_receipt(n):
    out(STDOUT)
    say("signer: ")
    show_signer()
    show(DOC, n)


def verify_receipt():
    read_receipt(2)
    n = size
    read_signature(3)
    read_signers(4)
    k = receipt_fault(n)
    if k:
        say("chips: ")
        say_signature_fault(k)
        out(EXIT + 1)
    show_receipt(n)


def check():
    read_requirement(2)
    read_receipt(4)
    n = size
    read_signature(5)
    read_signers(6)
    hash_file(3, 0)
    hex_digest(BUILD_HEX)
    # All five files are read, so from here on the answer is yes or no.
    no = disagreements()
    k = receipt_fault(n)
    if k:
        say("signature: ")
        say_signature_fault(k)
        no += 1
    if no:
        out(EXIT + 1)
    show_receipt(n)


# Ed25519. A number of the field has 16 cells of 16 bits, the smallest first. A cell can be a little
# larger until `settle` puts the number in its one form.


def carry(a):
    """Moves what is too large for a cell to the next one. 2^256 is 38 in this field."""
    i = 0
    c = 0
    while i < 16:
        c += m[a + i]
        m[a + i] = c % 65536
        c //= 65536
        i += 1
    m[a] += 38 * c


def multiply(to, a, b):
    i = 0
    while i < 32:
        m[PRODUCT + i] = 0
        i += 1
    i = 0
    while i < 16:
        x = m[a + i]
        j = 0
        while j < 16:
            m[PRODUCT + i + j] += x * m[b + j]
            j += 1
        i += 1
    i = 0
    while i < 16:
        m[to + i] = m[PRODUCT + i] + 38 * m[PRODUCT + 16 + i]
        i += 1
    carry(to)
    carry(to)


def plus(to, a, b):
    i = 0
    while i < 16:
        m[to + i] = m[a + i] + m[b + i]
        i += 1
    carry(to)


def minus(to, a, b):
    """It adds 2^257 - 76, which is 0 in this field, so no cell goes below 0."""
    i = 0
    while i < 16:
        m[to + i] = m[a + i] + 131070 - m[b + i]
        i += 1
    m[to] -= 74
    carry(to)


def settle(a):
    """The one form of the number, below 2^255 - 19."""
    i = 0
    while i < 3:
        c = m[a + 15]
        m[a + 15] = c % 32768
        m[a] += c // 32768 * 19
        carry(a)
        i += 1
    # Now it is below 2^255. It is too large when 19 more is 2^255 or more.
    c = 19
    j = 0
    while j < 16:
        c += m[a + j]
        m[T8 + j] = c % 65536
        c //= 65536
        j += 1
    if m[T8 + 15] > 32767:
        m[T8 + 15] -= 32768
        j = 0
        while j < 16:
            m[a + j] = m[T8 + j]
            j += 1


def copy_number(to, a):
    i = 0
    while i < 16:
        m[to + i] = m[a + i]
        i += 1


def power(to, a, n, skip, skip2):
    """a to a power of n bits. All bits are 1, but not these two."""
    copy_number(T7, ONE)
    while n:
        n -= 1
        multiply(T7, T7, T7)
        if n != skip and n != skip2:
            multiply(T7, T7, a)
    copy_number(to, T7)


def add_point(p, q):
    """p = p + q, for points as x, y, z and t = xy/z. It is right for each two points."""
    minus(T1, p + 16, p)
    minus(T5, q + 16, q)
    multiply(T1, T1, T5)
    plus(T2, p + 16, p)
    plus(T5, q + 16, q)
    multiply(T2, T2, T5)
    multiply(T3, p + 48, q + 48)
    multiply(T3, T3, D2)
    multiply(T4, p + 32, q + 32)
    plus(T4, T4, T4)
    minus(T5, T2, T1)
    plus(T6, T2, T1)
    minus(T1, T4, T3)
    plus(T2, T4, T3)
    multiply(p, T5, T1)
    multiply(p + 16, T2, T6)
    multiply(p + 32, T1, T2)
    multiply(p + 48, T5, T6)


def is_same(a, b):
    settle(a)
    settle(b)
    return equal(a, 16, b, 16)


def read_point(a):
    """Reads the 32 bytes of a key as the point POINT. It gives 0 when they are not one point."""
    i = 0
    while i < 16:
        m[POINT + 16 + i] = m[a + 2 * i] + 256 * m[a + 2 * i + 1]
        i += 1
    sign = m[POINT + 31] // 32768
    m[POINT + 31] = m[POINT + 31] % 32768
    copy_number(T1, POINT + 16)
    settle(T1)
    if not equal(T1, 16, POINT + 16, 16):
        return 0
    # x^2 = u / v, with u = y^2 - 1 and v = d y^2 + 1
    multiply(T1, POINT + 16, POINT + 16)
    multiply(T2, T1, D)
    minus(T1, T1, ONE)
    plus(T2, T2, ONE)
    # x = u v^3 (u v^7)^((p-5)/8)
    multiply(T3, T2, T2)
    multiply(T3, T3, T2)
    multiply(T4, T3, T1)
    multiply(T5, T3, T3)
    multiply(T5, T5, T2)
    multiply(T5, T5, T1)
    power(T5, T5, 252, 1, 1)
    multiply(POINT, T4, T5)
    multiply(T3, POINT, POINT)
    multiply(T3, T3, T2)
    if not is_same(T3, T1):
        minus(T1, ZERO, T1)
        if not is_same(T3, T1):
            return 0
        multiply(POINT, POINT, ROOT)
    settle(POINT)
    if m[POINT] % 2 != sign:
        minus(POINT, ZERO, POINT)
        settle(POINT)
        # Only 0 has the same sign twice.
        if m[POINT] % 2 != sign:
            return 0
    copy_number(POINT + 32, ONE)
    multiply(POINT + 48, POINT, POINT + 16)
    return 1


def below_order(a):
    """Whether the number in 16 cells is below the order of the base point."""
    i = 16
    while i and m[a + i - 1] == m[LIMIT + i - 1]:
        i -= 1
    if i == 0:
        return 0
    return m[a + i - 1] < m[LIMIT + i - 1]


def good_signature():
    """Ed25519. The hash is in DIGEST."""
    table(FIELDS, CURVE_NUMBERS)
    table(LIMIT, ORDER_NUMBERS)
    copy_number(ONE, BASE + 32)
    i = 0
    while i < 16:
        m[T1 + i] = m[sig_rs + 32 + 2 * i] + 256 * m[sig_rs + 33 + 2 * i]
        i += 1
    if not below_order(T1):
        return 0
    i = 0
    while i < 256:
        c = m[T1 + i // 16]
        m[S_BITS + i] = c % 2
        m[T1 + i // 16] = c // 2
        i += 1
    if not read_point(sig_key):
        return 0

    # The hash, modulo the order, one bit after the other from the top.
    i = 0
    while i < 16:
        m[REMAINDER + i] = 0
        i += 1
    n = 512
    while n:
        n -= 1
        j = DIGEST + n // 8
        # n % 8 goes from 7 to 0, so each time the top bit of the byte is next.
        c = m[j] * 2
        m[j] = c % 256
        c //= 256
        i = 0
        while i < 16:
            c += m[REMAINDER + i] * 2
            m[REMAINDER + i] = c % 65536
            c //= 65536
            i += 1
        if not below_order(REMAINDER):
            c = 1
            i = 0
            while i < 16:
                c += m[REMAINDER + i] + 65535 - m[LIMIT + i]
                m[REMAINDER + i] = c % 65536
                c //= 65536
                i += 1
    i = 0
    while i < 256:
        c = m[REMAINDER + i // 16]
        m[H_BITS + i] = c % 2
        m[REMAINDER + i // 16] = c // 2
        i += 1

    # A key of small order signs too much. Eight times such a key is nothing.
    i = 0
    while i < 4:
        copy_number(SUM + 16 * i, POINT + 16 * i)
        i += 1
    add_point(SUM, SUM)
    add_point(SUM, SUM)
    add_point(SUM, SUM)
    if is_same(SUM, ZERO):
        return 0

    # The point s B - h A must be the first half of the signature.
    minus(POINT, ZERO, POINT)
    minus(POINT + 48, ZERO, POINT + 48)
    copy_number(SUM, ZERO)
    copy_number(SUM + 16, ONE)
    copy_number(SUM + 32, ONE)
    copy_number(SUM + 48, ZERO)
    n = 256
    while n:
        n -= 1
        add_point(SUM, SUM)
        if m[S_BITS + n]:
            add_point(SUM, BASE)
        if m[H_BITS + n]:
            add_point(SUM, POINT)
    power(T1, SUM + 32, 255, 2, 4)
    multiply(SUM, SUM, T1)
    multiply(SUM + 16, SUM + 16, T1)
    settle(SUM)
    settle(SUM + 16)
    m[SUM + 31] += m[SUM] % 2 * 32768
    good = 1
    i = 0
    while i < 16:
        if m[SUM + 16 + i] != m[sig_rs + 2 * i] + 256 * m[sig_rs + 1 + 2 * i]:
            good = 0
        i += 1
    return good
