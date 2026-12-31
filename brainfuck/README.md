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

## Do not trust it

The Ed25519 here is our own code. `DD-ed25519-dalek-checks-signatures` says why that is a bad idea. No
expert looked at it, and the Kani proofs in `days/` say nothing about it.

It hashes about 2.4 MB in a second. A file of 1 GiB takes more than seven minutes, with 13 MiB of
memory.
