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

## Do not trust it

The hashes and the Ed25519 here are our own code. `DD-sha2-does-the-hashing` and
`DD-ed25519-dalek-checks-signatures` say why that is a bad idea. No expert looked at it, and the Kani
proofs in `days/` say nothing about it.
