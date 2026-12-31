"""Compiles `chips.src.py`, which is in a small part of Python, to brainfuck.

The language: numbers of 64 bits with no sign, one memory `m[...]`, `if`, `while`, `break`, functions
that do not call themselves, and `say("text")`. `inp()` is `,` and `out(x)` is `.`.

A statement with no call in it becomes nested brainfuck loops. All other code becomes numbered blocks
in one large loop, and the cell `pc` says which block comes next.
"""
import ast
import sys
from idioms import COMPARE, DIVIDE, LOAD, MULTIPLY, STORE

# The variables are to the left of cell 0, and the one with the most uses is the nearest. From cell 0 on
# come the cells for the parts of an expression, and then the memory. So the pointer never goes far.
TEMPS = 22
MASK = 2**64 - 1


class Compiler:
    def __init__(self, source, uses):
        self.uses, self.count = uses, {}
        order = sorted(uses, key=lambda name: -uses[name])
        self.place = {name: -1 - i for i, name in enumerate(order)}
        self.ram = TEMPS
        self.out, self.at, self.busy = [], 0, set()
        self.constants, self.functions, self.blocks = {}, {}, []
        self.strings, self.pool = {}, []
        for node in ast.parse(source).body:
            if isinstance(node, ast.FunctionDef) and not node.name.startswith("_"):
                self.functions[node.name] = node
                node.inline = any(d.id == "inline" for d in node.decorator_list)
            elif not isinstance(node, ast.Expr):
                # Real Python, for the numbers that the program needs.
                exec(compile(ast.Module([node], []), "constants", "exec"), self.constants)
        self.scope, self.loops, self.fresh = "", [], 0

    # Cells

    def go(self, cell):
        self.out.append(">" * (cell - self.at) if cell > self.at else "<" * (self.at - cell))
        self.at = cell

    def put(self, cell, text):
        self.go(cell)
        self.out.append(text)

    def temp(self, size=1):
        cell = next(c for c in range(TEMPS) if not any(c + i in self.busy for i in range(size)))
        assert cell + size <= TEMPS, "too many temporary cells"
        self.busy.update(range(cell, cell + size))
        return cell

    def free(self, cell, size=1):
        """The cells must be 0 again."""
        self.busy.difference_update(range(cell, cell + size))

    def var(self, name):
        self.count[name] = self.count.get(name, 0) + 1
        return self.place.get(name, -1)

    def name(self, name):
        return self.var(name if name.startswith("$") or name in self.globals_ else f"{self.scope}.{name}")

    def loop(self, cell):
        self.put(cell, "[")

    def end(self, cell):
        self.put(cell, "]")

    def move(self, cell, to, sign="+"):
        self.loop(cell)
        self.out.append("-")
        self.put(to, sign)
        self.end(cell)

    def copy(self, cell, to, sign="+"):
        spare = self.temp()
        self.loop(cell)
        self.out.append("-")
        self.put(to, sign)
        self.put(spare, "+")
        self.end(cell)
        self.move(spare, cell)
        self.free(spare)

    def build(self, number, cell):
        """Adds a large number to an empty cell, one digit of base 16 after the other."""
        spare = self.temp()
        for i, digit in enumerate(f"{number:x}"):
            if i:
                self.loop(cell)
                self.out.append("-")
                self.put(spare, "+" * 16)
                self.end(cell)
                self.move(spare, cell)
            self.put(cell, "+" * int(digit, 16))
        self.free(spare)

    # Expressions

    def constant(self, e):
        """The number, when the compiler can already know it."""
        if isinstance(e, ast.Constant) and isinstance(e.value, str):
            if len(e.value) == 1:
                return ord(e.value)
            if e.value not in self.strings:
                self.strings[e.value] = self.constants["STRINGS"] + len(self.pool)
                self.pool += [*e.value.encode(), 0]
            return self.strings[e.value]
        if any(isinstance(n, ast.Name) and n.id not in self.constants for n in ast.walk(e)):
            return None
        if any(isinstance(n, (ast.Call, ast.Subscript, ast.BoolOp, ast.Compare)) for n in ast.walk(e)):
            return None
        if any(isinstance(n, ast.Constant) and isinstance(n.value, str) for n in ast.walk(e)):
            return None
        return eval(compile(ast.fix_missing_locations(ast.Expression(e)), "constant", "eval"), self.constants) & MASK

    def add(self, e, to, sign="+"):
        """Adds an expression to a cell, or takes it away."""
        number = self.constant(e)
        if number is not None:
            if number <= 24:
                self.put(to, sign * number)
            elif number < 2**20:
                cell = self.temp()
                self.build(number, cell)
                self.move(cell, to, sign)
                self.free(cell)
            else:
                self.copy(self.var(f"#{number}"), to, sign)
        elif isinstance(e, ast.Name) and self.name(e.id) != to:
            self.copy(self.name(e.id), to, sign)
        elif isinstance(e, ast.BinOp) and isinstance(e.op, (ast.Add, ast.Sub)):
            self.add(e.left, to, sign)
            self.add(e.right, to, sign if isinstance(e.op, ast.Add) else "-+"[sign == "-"])
        else:
            cell = self.value(e)
            self.move(cell, to, sign)
            self.free(cell)

    def value(self, e):
        """The value of an expression in a new cell."""
        if isinstance(e, ast.BinOp) and isinstance(e.op, (ast.Mult, ast.FloorDiv, ast.Mod)) and self.constant(e) is None:
            return self.multiply(e) if isinstance(e.op, ast.Mult) else self.divide(e)
        if isinstance(e, ast.Subscript):
            index = self.value(e.slice)
            self.move(index, self.ram)
            self.free(index)
            self.put(self.ram, LOAD)
            return self.moved(self.ram + 2)
        if isinstance(e, ast.Compare):
            return self.compare(e)
        if isinstance(e, ast.BoolOp):
            return self.both(e.values, isinstance(e.op, ast.Or))
        if isinstance(e, ast.UnaryOp) and isinstance(e.op, ast.Not):
            return self.no(self.value(e.operand))
        cell = self.temp()
        if isinstance(e, ast.Call):
            if e.func.id == "inp":
                self.put(cell, ",")
                return cell
            self.free(cell)
            return self.inline(e)
        if isinstance(e, ast.Name) and self.constant(e) is None:
            self.copy(self.name(e.id), cell)
        else:
            self.add(e, cell)
        return cell

    def moved(self, cell):
        to = self.temp()
        self.move(cell, to)
        return to

    def multiply(self, e):
        f = self.temp(4)
        self.add(e.left, f)
        self.add(e.right, f + 1)
        self.put(f, MULTIPLY)
        self.free(f, 4)
        self.busy.add(f + 2)
        return f + 2

    def divide(self, e):
        f = self.temp(6)
        self.add(e.left, f)
        self.add(e.right, f + 1)
        self.put(f, DIVIDE)
        keep = f + 3 if isinstance(e.op, ast.FloorDiv) else f + 2
        for cell in range(f + 1, f + 4):
            if cell != keep:
                self.put(cell, "[-]")
        self.free(f, 6)
        self.busy.add(keep)
        return keep

    def no(self, cell):
        """1 when the cell is 0. It empties the cell."""
        result = self.temp()
        self.put(result, "+")
        self.loop(cell)
        self.out.append("[-]")
        self.put(result, "-")
        self.end(cell)
        self.free(cell)
        return result

    def compare(self, e):
        if len(e.ops) == 2:
            parts = [ast.Compare(e.left, e.ops[:1], e.comparators[:1]), ast.Compare(e.comparators[0], e.ops[1:], e.comparators[1:])]
            return self.both(parts, False)
        op, a, b = e.ops[0], e.left, e.comparators[0]
        if isinstance(op, (ast.Eq, ast.NotEq)):
            cell = self.temp()
            self.add(a, cell)
            self.add(b, cell, "-")
            return cell if isinstance(op, ast.NotEq) else self.no(cell)
        if isinstance(op, (ast.Gt, ast.LtE)):
            a, b = b, a
        f = self.temp(4)
        self.add(a, f)
        self.add(b, f + 1)
        self.put(f, COMPARE)
        self.free(f, 4)
        self.busy.add(f + 1)
        return f + 1 if isinstance(op, (ast.Lt, ast.Gt)) else self.no(f + 1)

    def both(self, parts, either):
        """`and`, or with `either` also `or`. It looks at a part only when the parts before need it."""
        result = self.temp()

        def rest(parts):
            if not parts:
                self.put(result, "+")
                return
            cell = self.value(parts[0])
            cell = self.no(cell) if either else cell
            self.loop(cell)
            self.out.append("[-]")
            rest(parts[1:])
            self.end(cell)
            self.free(cell)

        rest(parts)
        return self.no(result) if either else result

    def inline(self, call):
        function, scope = self.functions[call.func.id], self.scope
        assert function.inline, call.func.id
        cells = [self.value(a) for a in call.args]
        self.scope = function.name
        for cell, arg in zip(cells, function.args.args, strict=True):
            self.set(self.name(arg.arg), cell)
        *body, last = function.body
        for s in body:
            self.statement(s)
        result = self.value(last.value)
        self.scope = scope
        return result

    # Statements

    def set(self, to, cell):
        self.put(to, "[-]")
        self.move(cell, to)
        self.free(cell)

    def statement(self, s):
        """A statement with no call in it."""
        if isinstance(s, ast.AugAssign):
            if isinstance(s.target, ast.Name) and isinstance(s.op, (ast.Add, ast.Sub)):
                self.add(s.value, self.name(s.target.id), "+" if isinstance(s.op, ast.Add) else "-")
                return
            s = ast.Assign([s.target], ast.BinOp(s.target, s.op, s.value))
        if isinstance(s, ast.Assign):
            target = s.targets[0]
            if isinstance(target, ast.Name):
                self.set(self.name(target.id), self.value(s.value))
                return
            value, index = self.value(s.value), self.value(target.slice)
            self.move(value, self.ram + 2)
            self.move(index, self.ram)
            self.free(value)
            self.free(index)
            self.put(self.ram, STORE)
        elif isinstance(s, ast.If):
            cell = self.value(s.test)
            other = self.temp() if s.orelse else None
            if s.orelse:
                self.put(other, "+")
            self.loop(cell)
            self.out.append("[-]")
            if s.orelse:
                self.put(other, "-")
            for part in s.body:
                self.statement(part)
            self.end(cell)
            self.free(cell)
            if s.orelse:
                self.loop(other)
                self.out.append("-")
                for part in s.orelse:
                    self.statement(part)
                self.end(other)
                self.free(other)
        elif isinstance(s, ast.While):
            cell = self.temp()
            self.add(s.test, cell)
            self.loop(cell)
            self.out.append("[-]")
            for part in s.body:
                self.statement(part)
            self.add(s.test, cell)
            self.end(cell)
            self.free(cell)
        elif isinstance(s, ast.Expr) and isinstance(s.value, ast.Call):
            self.builtin(s.value)
        elif not isinstance(s, (ast.Pass, ast.Global)) and not isinstance(getattr(s, "value", None), ast.Constant):
            raise SyntaxError(ast.dump(s))

    def builtin(self, call):
        what, args = call.func.id, call.args
        if what == "out":
            cell = self.value(args[0])
            self.put(cell, ".[-]")
            self.free(cell)
        elif what == "say":
            cell, now = self.temp(), 0
            for byte in args[0].value.encode():
                self.put(cell, ("+" * (byte - now) if byte > now else "-" * (now - byte)) + ".")
                now = byte
            self.out.append("[-]")
            self.free(cell)
        elif what == "table":
            self.table(self.constant(args[0]), self.constants[args[1].id])
        else:
            raise SyntaxError(f"no function {what}")

    def table(self, address, numbers):
        pointer = self.temp()
        self.build(address, pointer)
        for number in numbers:
            self.build(number, self.ram + 2)
            self.copy(pointer, self.ram)
            self.put(self.ram, STORE)
            self.put(pointer, "+")
        self.put(pointer, "[-]")
        self.free(pointer)

    # Blocks

    def calls(self, node):
        """Whether this needs more than nested loops."""
        if isinstance(node, (ast.Break, ast.Return)):
            return True
        if isinstance(node, ast.Call) and node.func.id in self.functions and not self.functions[node.func.id].inline:
            return True
        return any(self.calls(n) for n in ast.iter_child_nodes(node))

    def new(self):
        self.blocks.append(None)
        return len(self.blocks)

    def start(self, block):
        self.block, self.out, self.at = block, [], 0

    def jump(self, block):
        """Ends the block. The next block of the program is `block`."""
        self.put(self.var("$pc"), "[-]")
        self.add(ast.Constant(block), self.var("$pc"))
        self.finish()

    def finish(self):
        self.go(0)
        assert not self.busy, self.busy
        self.blocks[self.block - 1] = "".join(self.out)

    def lift(self, e):
        """Takes each call out of an expression, and puts a variable in its place."""
        compiler = self

        class Lift(ast.NodeTransformer):
            def visit_BoolOp(self, node):
                assert not any(compiler.calls(v) for v in node.values[1:]), "a call after `and` or `or`"
                return self.generic_visit(node)

            def visit_Call(self, node):
                self.generic_visit(node)
                if not compiler.calls(node):
                    return node
                compiler.call(node)
                compiler.fresh += 1
                name = f"$call{compiler.fresh % 4}"
                compiler.set(compiler.var(name), compiler.value(ast.Name("$result")))
                return ast.Name(name)

        return Lift().visit(e) if self.calls(e) else e

    def call(self, node):
        function = self.functions[node.func.id]
        cells = [self.value(a) for a in node.args]
        for cell, arg in zip(cells, function.args.args, strict=True):
            self.set(self.var(f"{function.name}.{arg.arg}"), cell)
        after = self.new()
        back = self.var(f"${function.name}")
        self.put(back, "[-]")
        self.add(ast.Constant(after), back)
        self.jump(self.entry[function.name])
        self.start(after)

    def lower(self, statements):
        """Writes statements to blocks. It says whether the code after them can run."""
        for s in statements:
            if not self.calls(s):
                self.statement(s)
            elif isinstance(s, ast.If):
                test = self.lift(s.test)
                yes, no, after = self.new(), self.new(), self.new()
                pc = self.var("$pc")
                self.put(pc, "[-]")
                self.statement(ast.If(test, [ast.Assign([ast.Name("$pc")], ast.Constant(yes))], [ast.Assign([ast.Name("$pc")], ast.Constant(no))]))
                self.finish()
                for block, body in ((yes, s.body), (no, s.orelse)):
                    self.start(block)
                    if self.lower(body):
                        self.jump(after)
                self.start(after)
            elif isinstance(s, ast.While):
                top, after = self.new(), self.new()
                self.jump(top)
                self.start(top)
                self.loops.append(after)
                if self.lower([ast.If(s.test, s.body, [ast.Break()])]):
                    self.jump(top)
                self.loops.pop()
                self.start(after)
            elif isinstance(s, ast.Break):
                self.jump(self.loops[-1])
                return False
            elif isinstance(s, ast.Return):
                if s.value:
                    value = self.lift(s.value)
                    self.set(self.var("$result"), self.value(value))
                self.leave()
                return False
            elif isinstance(s, ast.Expr):
                self.call(s.value) if s.value.func.id in self.functions else self.statement(ast.Expr(self.lift(s.value)))
            else:
                s.value = self.lift(s.value)
                self.statement(s)
        return True

    def leave(self):
        self.set(self.var("$pc"), self.value(ast.Name(f"${self.scope}")))
        self.finish()

    def program(self):
        self.globals_ = {n for f in self.functions.values() for s in ast.walk(f) if isinstance(s, ast.Global) for n in s.names}
        real = [f for f in self.functions.values() if not f.inline]
        self.entry = {f.name: self.new() for f in real}
        for function in real:
            self.scope = function.name
            self.start(self.entry[function.name])
            if self.lower(function.body):
                self.leave()
        bodies = list(self.blocks)
        # The start: the constants, the texts, and then the block of `main`.
        self.start(1)
        self.out.append(">" * len(self.uses))
        for name in sorted(self.uses):
            if name.startswith("#"):
                self.build(int(name[1:]), self.var(name))
        self.constants["$POOL"] = self.pool
        self.table(self.constants["STRINGS"], self.pool)
        pc = self.var("$pc")
        self.add(ast.Constant(self.entry["main"]), pc)
        self.loop(pc)
        size = 24
        for first in range(0, len(bodies), size):
            # One group of blocks. The group runs only when pc is in it.
            group = ast.Compare(ast.Constant(first), [ast.Lt(), ast.LtE()], [ast.Name("$pc"), ast.Constant(first + size)])
            cell = self.value(group)
            self.loop(cell)
            self.out.append("[-]")
            for number in range(first, min(first + size, len(bodies))):
                test = self.value(ast.Compare(ast.Name("$pc"), [ast.Eq()], [ast.Constant(number + 1)]))
                self.loop(test)
                self.out.append("[-]")
                self.go(0)
                self.out.append(bodies[number])
                self.end(test)
                self.free(test)
            self.end(cell)
            self.free(cell)
        self.end(pc)
        return "".join(self.out)


def compile_text(source):
    # Each run counts how often the program uses a cell. The next one puts those cells first.
    uses, text = {}, ""
    for _ in range(4):
        compiler = Compiler(source, uses)
        text = compiler.program()
        if compiler.count.keys() == uses.keys() and compiler.count == uses:
            break
        uses = compiler.count
    assert compiler.count.keys() == uses.keys()
    return text, compiler


if __name__ == "__main__":
    text, _ = compile_text(open(sys.argv[1], encoding="utf-8").read())
    print("\n".join(text[i : i + 100] for i in range(0, len(text), 100)))
