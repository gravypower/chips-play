# chips in assembly

This is a build of chips in x86-64 assembly, for days 0 to 8. It has no compiler, no C library and no
other library. It speaks to the kernel of Linux itself. The program is one file of 29 KB.

"By hand" means that no compiler made the code: each instruction is there as it was typed. An AI model
typed it. The macros of the assembler repeat the rounds of a hash and the rows of a multiplication.

## Build it and run the cases

```sh
sh build.sh
CHIPS_BIN="$PWD/chips" cargo test -p chips --test days
```

`build.sh` needs `as` and `ld` from binutils, on Linux with an x86-64 processor. The pipeline runs it
too.

## The files

| File | What it has |
|---|---|
| `main.s` | The command line, and one function for each command |
| `system.s` | All that asks the kernel for something: the files, the output and the exit code |
| `text.s` | UTF-8, and the readers of a requirement, of evidence and of a receipt |
| `hash.s` | SHA-256 and SHA-512 |
| `signature.s` | Base64, the format of an SSH signature, the list of signers, and the one function that says yes to a signature |
| `curve.s` | Ed25519 |
| `macros.inc` | What all of them use, and how a function takes its values |

## Do not trust it

The hashes and the Ed25519 here are our own code. `DD-sha2-does-the-hashing` and
`DD-ed25519-dalek-checks-signatures` say why that is a bad idea. No expert looked at it, the Kani proofs
in `days/` say nothing about it, and in assembly no compiler finds a mistake for you.

It hashes about 200 MB in a second. The Rust build is faster, because it uses the instructions that a
processor has for SHA-256.
