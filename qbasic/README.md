# chips in QBasic

This is a build of chips in QBasic, for days 0 to 8. The compiler is
[FreeBASIC](https://www.freebasic.net) in its mode for old QBasic programs, `-lang qb`. In that mode, an
`INTEGER` has 16 bits, a `LONG` has 32 bits, and there is nothing larger.

It does not run in the QBasic of DOS. It needs Linux for the files and the exit codes, a `LONG` that
starts again when it is too large, and texts of more than 32 KB.

## Build it and run the cases

```sh
sh build.sh
CHIPS_BIN="$PWD/chips" cargo test -p chips --test days
```

`build.sh` gets FreeBASIC 1.10.1 and checks the fingerprint of the archive. It needs gcc and binutils, on
Linux with an x86-64 processor. The pipeline runs it too.

## The files

| File | What it has |
|---|---|
| `CHIPS.BAS` | The command line, and one `SUB` for each longer command |
| `LINUX.BI`, `LINUX.BAS` | What stands in for DOS: the files, the output and the exit code |
| `TEXT.BAS` | UTF-8, lines, ids and titles |
| `EVIDENCE.BAS` | The readers of a requirement, of evidence and of a receipt |
| `HASH.BAS` | SHA-256 and SHA-512 |
| `SIGN.BAS` | Base64, SSH signatures, the list of signers, and the one function that says yes to a signature |
| `CURVE.BAS` | Ed25519 |

## What QBasic does not have

- **A shift.** To move bits, the hashes divide and multiply by a power of 2.
- **A number of 64 bits.** SHA-512 uses two `LONG`s for each.
- **A part of an array as a parameter.** So Ed25519 has all its numbers in one array, and each `SUB` takes
  the numbers of the rows. The numbers are `DOUBLE`s, but each one is a whole number and small enough to
  be exact.
- **Standard error, and a test for a pipe.** `LINUX.BI` declares seven functions of the C library for this.

When you change the code, build it with `-exx` in place of `-e`. Then the program also stops at an index
that is outside an array. It is about 25 times slower.

## What it assumes

Another compiler, other options or another computer can break these. The cases find most of that.

- **A `LONG` has 32 bits and starts again when it is too large.** The hashes need that. QBasic itself
  stops with an error there.
- **An `INTEGER` has 16 bits.** So `&HFF00` is less than 0, and the code writes `&HFF00&`.
- **A `DOUBLE` is exact for a whole number up to 2^53.** No number in `CURVE.BAS` gets larger.
- **`\` comes after `*`.** So `a \ b * c` is `a \ (b * c)`, and the code has parentheses there.
- **True is -1 and false is 0.** The code uses a comparison as a number for a carry. `AND` and `OR` work on
  bits, and both sides are always calculated.
- **FreeBASIC compares an expression with `&H80000000&` in it without a sign.** So `AddPair` puts it in a
  `LONG` first.
- **`VAL` gives a `DOUBLE`.** A `LONG` cannot take the upper half of the 32-bit numbers from it, so
  `HexLong&` reads two halves.
- **The smallest byte of a number is first.** `CVL`, `MKL$` and the buffer of the hash need that.
- **A text can be longer than 32 KB**, and it can have a byte of 0 in it. QBasic has only the second.
- **A variable starts at 0 or empty each time that a `SUB` starts.**
- **The type of a file is at byte 24 of what `fstat` gives**, and the numbers of the errors are those of
  Linux on x86-64.
- **The linker finds `libtinfo.so.6`.** FreeBASIC needs it, and `build.sh` makes a link to it.

## Do not trust it

The hashes and the Ed25519 here are our own code. `DD-sha2-does-the-hashing` and
`DD-ed25519-dalek-checks-signatures` say why that is a bad idea. No expert looked at it, and the Kani
proofs in `days/` say nothing about it.
