"""Translates brainfuck to C: `translate.py program.bf > program.c`.

It takes any brainfuck. A cell has 64 bits, and it goes from its largest number to 0. `host.h` says what
`,` and `.` do. Nothing here knows what the program is about.
"""
import re
import sys
from idioms import COMPARE, DIVIDE, LOAD, MULTIPLY, STORE

FAST = {
    LOAD: ("L", "p[{2}] = p[{3} + 4 * p[{0}]]; p[{0}] = 0;"),
    STORE: ("S", "p[{3} + 4 * p[{0}]] = p[{2}]; p[{0}] = 0; p[{2}] = 0;"),
    MULTIPLY: ("M", "p[{2}] += p[{0}] * p[{1}]; p[{0}] = 0; p[{1}] = 0;"),
    DIVIDE: ("D", "{{ u64 n = p[{0}], d = p[{1}]; p[{3}] = n / d; p[{2}] = n % d; p[{1}] = d - n % d; p[{0}] = 0; }}"),
    COMPARE: ("C", "p[{1}] = p[{1}] > p[{0}] ? p[{1}] - p[{0}] : 0; p[{0}] = 0;"),
}
BY_LETTER = {letter: code for letter, code in FAST.values()}


def simple(body):
    """`[-]`, a move or a copy: the factor of each cell. Nothing when the loop does more."""
    at, cells = 0, {}
    for c in body:
        if c in "<>":
            at += 1 if c == ">" else -1
        else:
            cells[at] = cells.get(at, 0) + (1 if c == "+" else -1)
    return cells if at == 0 and cells.get(0) == -1 else None


def balanced(code):
    """For each `[`, whether its loop always ends at the cell where it started."""
    stack, good, depth, ok = [], {}, 0, True
    for i, c in enumerate(code):
        if c == ">":
            depth += 1
        elif c == "<":
            depth -= 1
        elif c == "[":
            stack.append((i, depth, ok))
            ok = True
        elif c == "]":
            start, before, outer = stack.pop()
            good[start] = ok and depth == before
            ok, depth = outer and good[start], before
    return good


def translate(text, fast=True):
    code = re.sub(r"[^][<>+.,-]", "", text)
    if fast:
        for idiom, (letter, _) in FAST.items():
            code = code.replace(idiom, letter)
    good, functions = balanced(code), []
    stack, lines, at = [], [], 0
    for token in re.finditer(r"\[[-+<>]*\]|[+-]+|[<>]+|.", code):
        t = token.group()
        if t[0] in "<>":
            at += t.count(">") - t.count("<")
        elif t[0] in "+-":
            if change := t.count("+") - t.count("-"):
                lines.append(f"p[{at}] += {change}u;" if change > 0 else f"p[{at}] -= {-change}u;")
        elif t == ".":
            lines.append(f"host_out(p[{at}]);")
        elif t == ",":
            lines.append(f"p[{at}] = host_in();")
        elif t in BY_LETTER:
            lines.append(BY_LETTER[t].format(*range(at, at + 5)))
        elif len(t) > 1 and (cells := simple(t[1:-1])) is not None:
            for k, factor in cells.items():
                if k:
                    lines.append(f"p[{at + k}] += p[{at}] * (u64){factor};" if factor != 1 else f"p[{at + k}] += p[{at}];")
            lines.append(f"p[{at}] = 0;")
        else:
            for i, c in enumerate(t):
                if c == "[":
                    stays = good[token.start() + i]
                    if not stays:
                        lines.append(f"p += {at};")
                        at = 0
                    stack.append((lines, at, stays))
                    lines = []
                elif c == "]":
                    body, (lines, start, stays) = lines, stack.pop()
                    if not stays:
                        body.append(f"p += {at};")
                    at = start
                    loop = [f"while (p[{start}]) {{", *body, "}"]
                    # A large loop becomes a function, so that the C compiler has small pieces.
                    if stays and len(body) > 60:
                        functions.append([f"static void f{len(functions)}(u64 *p) {{", *loop, "}"])
                        loop = [f"f{len(functions) - 1}(p);"]
                    lines += loop
                elif c in "<>":
                    at += 1 if c == ">" else -1
                else:
                    lines.append(f"p[{at}] {c}= 1;")
    assert not stack, "a [ with no ]"
    functions.append(["void program(u64 *p) {", *lines, "}"])
    return '#include "host.h"\n' + "\n".join("\n".join(f) for f in functions) + "\n"


if __name__ == "__main__":
    sys.stdout.write(translate(open(sys.argv[1], encoding="utf-8").read(), "--slow" not in sys.argv))
