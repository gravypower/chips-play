"""Tests the compiler and the translator. A small interpreter is the judge. Its only trick is that
`[-]` is one step, because a number below 0 wraps to almost 2^64."""
import random
import re
from pathlib import Path
from compiler import compile_text
from idioms import COMPARE, DIVIDE, LOAD, MULTIPLY, STORE


def run(code, tape=(), data=()):
    """Runs brainfuck, one instruction after the other."""
    code = re.sub(r"[^][<>+.,-]", "", code)
    match, stack = {}, []
    for i, c in enumerate(code):
        if c == "[":
            stack.append(i)
        elif c == "]":
            match[i] = stack.pop()
            match[match[i]] = i
    tape, at, i, data, out = [*tape, *[0] * 4000], 0, 0, iter(data), []
    while i < len(code):
        c = code[i]
        if c == ">": at += 1
        elif c == "<": at -= 1
        elif c == "+": tape[at] = (tape[at] + 1) % 2**64
        elif c == "-": tape[at] = (tape[at] - 1) % 2**64
        elif c == ".": out.append(tape[at])
        elif c == ",": tape[at] = next(data, -1) + 1
        elif c == "[" and code[i : i + 3] == "[-]": tape[at], i = 0, i + 2
        elif c == "[" and not tape[at]: i = match[i]
        elif c == "]" and tape[at]: i = match[i]
        assert at >= 0
        i += 1
    return tape, at, out


def same(code, before, after):
    tape, at, _ = run(code, before)
    assert (tape[: len(after)], at) == (list(after), 0), (before, tape[: len(after)], at, after)


# What `translate.py` does in C for each idiom, against what the brainfuck does.
for a in range(12):
    for b in range(12):
        same(MULTIPLY, [a, b, 5, 0], [0, 0, 5 + a * b, 0])
        same(COMPARE, [a, b, 0, 0], [0, max(b - a, 0), 0, 0])
        if b > 1:
            same(DIVIDE, [a, b, 0, 0, 0, 0], [0, b - a % b, a % b, a // b, 0, 0])
for i in range(6):
    slots = [[0, 0, 0, 10 + k] for k in range(8)]
    slots[0][0] = i
    after = [[0, 0, 0, 10 + k] for k in range(8)]
    after[0][2] = 10 + i
    same(LOAD, sum(slots, []), sum(after, []))
    slots[0][2], after[0][2], after[i][3] = 99, 0, 99
    same(STORE, sum(slots, []), sum(after, []))

# A program with a bit of everything, against Python itself.
SOURCE = '''
STRINGS = 20
LIST = [300, 7]
@inline
def twice(x):
    x = x + 0
    return x * 2
def small(a, b):
    if a < b:
        return a
    return b
def count(n):
    global total
    i = 0
    while 1:
        if i == n:
            break
        total += small(i, 3)
        i += 1
    return total
def main():
    global total
    a = inp() - 1
    b = inp() - 1
    out(a + b); out(a * b); out(a // b); out(a % b); out(a - b + 50)
    out(a < b); out(a <= b); out(a == b); out(a != b and 1 <= a <= 9); out(not a or b > 4)
    m[a] = twice(b) + 1
    m[a] += 1
    out(m[a]); out(small(a, b) + count(b))
    table(9, LIST)
    out(m[9]); out(m[10]); out(m["hey" + 1 - 0] if 0 else m[20])
    say("ok")
'''.replace('out(m["hey" + 1 - 0] if 0 else m[20])', 't = "hey"; out(m[t + 1])').replace("; ", "\n    ")
program, _ = compile_text(SOURCE)
rng = random.Random(1)
for _ in range(4):
    a, b, total = rng.randrange(8), rng.randrange(2, 8), 0
    for i in range(b):
        total += min(i, 3)
    truth = [a + b, a * b, a // b, a % b, a - b + 50]
    flags = [a < b, a <= b, a == b, a != b and 1 <= a <= 9, not a or b > 4]
    truth += [bool(f) for f in flags] + [2 * b + 2, min(a, b) + total, 300, 7, ord("e"), *b"ok"]
    found = run(program, data=[a, b])[2]
    found[5:10] = [bool(f) for f in found[5:10]]
    assert found == truth, (a, b, found, truth)

# The program in the repository is the one that the source gives.
here = Path(__file__).parent
text, _ = compile_text((here / "chips.src.py").read_text(encoding="utf-8"))
assert text == (here / "chips.bf").read_text(encoding="utf-8").replace("\n", ""), "chips.bf is old"

print("ok")
