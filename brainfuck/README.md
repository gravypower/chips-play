# chips in brainfuck

This is a build of chips in brainfuck, for days 0 to 8. It is a joke, and it passes all the cases.

`chips.bf` is the program: 3 MB, and only the eight instructions. All that chips decides is in there:
the commands, UTF-8, the form of each document, base64, SHA-256, SHA-512, Ed25519 and the last yes or
no.

## Build it and run the cases

```sh
sh build.sh
CHIPS_BIN="$PWD/chips" cargo test -p chips --test days
```

`build.sh` needs Linux, Python 3 and a C compiler. The pipeline runs it too.

## The files

| File | What it is |
|---|---|
| `chips.bf` | The program |
| `chips.src.py` | What a person wrote. It looks like Python, but it is a small language with numbers and one memory. |
| `compiler.py` | Makes `chips.bf` from it |
| `translate.py` | Makes C from any brainfuck |
| `host.c`, `host.h` | Opens files, gives the arguments and the bytes to the program, and ends with the exit code that the program says |
| `idioms.py` | The five long pieces of brainfuck that the translator knows by heart |
| `test.py` | Runs the pieces and a small program in a slow interpreter, and compares. It also checks that `chips.bf` is not old. |

After a change in `chips.src.py`, from this folder:

```sh
python3 compiler.py chips.src.py > chips.bf
python3 test.py
```

## Where it is not pure

- **Nobody typed `chips.bf`.** The compiler wrote it.
- **The host does what brainfuck cannot do.** Brainfuck has one input, one output and no exit code. So
  a `.` with a number of 256 or more is a request to the host, such as "open the file with the name in
  argument 2". The host knows no command, no hash and no signature.
- **A cell has 64 bits.** Many interpreters have cells of 8 bits, and they cannot run this program.
- **The translator takes five short cuts:** multiply, divide, compare, and read and write the memory.
  Each one is normal brainfuck, and gives the same result one step at a time. But then a signature
  takes longer than anybody can wait.

## What it assumes

Another compiler, other options or another computer can break these. The cases find most of that.

Brainfuck has no standard, so each interpreter makes its own choices. `chips.bf` needs these:

- **A cell has 64 bits and no sign.** One less than 0 is the largest number.
- **The program starts at the left end of the memory, and never goes to the left of it.** There must be
  enough cells to the right. The host reserves 4 GiB of addresses for them, and the system gives real
  memory only for the cells that the program touches. With a lower limit for addresses, such as from
  `ulimit -v`, chips ends with 3.
- **All cells start at 0.**
- **`,` gives the next byte plus 1, and 0 at the end.** Many interpreters give the byte itself, and give 0,
  -1 or nothing at the end.
- **`.` with 256 or more is a request to the host.** The start of `host.c` has the list.
- **Each other character is a comment.**

The translator and the host need more:

- **The five short cuts do the same as the brainfuck that they replace.** That is only true when the cells
  next to them are 0, and the compiler makes sure of it. `test.py` compares them.
- **A `uint64_t` in C starts again when it is too large.** The C standard says so.
- **The host is for Linux.** `translate.py` needs Python 3.8 or newer.

## Do not trust it

The Ed25519 here is our own code. `DD-ed25519-dalek-checks-signatures` says why that is a bad idea. No
expert looked at it, and the Kani proofs in `days/` say nothing about it.

It hashes about 2.4 MB in a second. A file of 1 GiB takes more than seven minutes, with 13 MiB of
memory.
