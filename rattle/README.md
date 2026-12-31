# chips in Rattle

This is the source of chips in [Rattle](https://github.com/anthropics/rattle), for days 0 to 8. Rattle
is a research preview of a language like Rust, in which you can prove that a program is correct.

**The Rattle compiler has not seen this code yet.** Rattle has no compiler to download. To build one
takes four to six hours on 12 cores with 32 GB of memory, and we did not have such a computer. So expect
that the compiler refuses some lines at first.

What we know comes from `rustc`. The code uses the part of Rattle that is also Rust, and that build
passes all the cases.

## Try it with rustc

```sh
sh rattle/try.sh
CHIPS_BIN="$PWD/chips" cargo test -p chips --test days
```

## Build it with Rattle

You need Linux on x86-64, and the tools that Rattle's README names.

```sh
git clone https://github.com/anthropics/rattle ../rattle
(cd ../rattle/antt && rustup target add x86_64-unknown-linux-musl)
(cd ../rattle/rattle && ./bootstrap.sh)
RATTLE="$PWD/../rattle/rattle" sh rattle/build.sh
```

The code is for commit `3237c14` of Rattle. Nobody has run `rattle/build.sh` yet.

It is not in the root of the repository, so the pipeline does not use it. **On this branch, a green
pipeline says nothing about the code in this folder.**

## The files

| File | What it has |
|---|---|
| `parts/src/text.rt` | The small readers of bytes. This file is in plain Rattle, which asks for proofs. |
| `parts/src/document.rt` | The reader of a requirement |
| `parts/src/evidence.rt` | The reader and the writer of evidence, and the reader of a receipt |
| `parts/src/hash.rt` | SHA-256 and SHA-512 |
| `parts/src/field.rt`, `parts/src/curve.rt` | Ed25519 |
| `parts/src/signature.rt` | An SSH signature, and the one function that says yes to it |
| `parts/src/signers.rt` | The list of signers |
| `chips/src/files.rt` | All that opens a file |
| `chips/src/main.rt` | The command line |

## What it assumes

These are about Rattle. They come from its documents and its source at commit `3237c14`, and nobody has
tested them:

- **`#![dialect(Rust)]` takes ordinary Rust**, and the modules of a file with that line get it too. So
  `main.rt` has it for `files.rt`.
- **In that dialect, a sum that is too large and an index that is outside an array stop the program.**
- **`text.rt` is not in that dialect, and there this is not true.** With no proofs, a range that is outside a
  text is undefined there. So each loop in that file must be right, and only the tests with `rustc` say that.
- **The library of Rattle does the same as that of Rust** for the parts that the code uses, such as
  `args_os`, `custom_flags` and `as_encoded_bytes`.
- **`build --unproved` makes a program with no proofs.**
- **The command in `build.sh` is right for that commit.**

The build with `rustc` needs these too:

- **A sum that is too large stops the program.** `try.sh` asks `rustc` for that. Only the hashes need numbers
  that start again, and they say so with `wrapping_add`.
- **A `u128` is there.** `field.rt` puts the products of two parts in it.
- **The computer is Linux on x86-64.** `files.rt` has the number of `O_NONBLOCK` for it, and a length of
  32 bits fits in a `usize`.
- **Standard output is open.** When it is closed before the start, the library of Rust opens `/dev/null` in its place.
  Then chips cannot see that nobody gets the answer, and it ends with 0. For a full disk or a reader
  that is gone, it ends with 3.

## Do not trust it

Nothing here is proved. There are no contracts and no proofs yet, and `build.sh` skips the proofs.

Rattle has no packages, so the hashes and the Ed25519 are our own code. `DD-sha2-does-the-hashing` and
`DD-ed25519-dalek-checks-signatures` say why that is a bad idea. Rattle itself has had no security audit.
