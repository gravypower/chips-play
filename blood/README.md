# chips in Blood

This is a build of chips in [Blood](https://github.com/anomalyco/blood), for days 0 to 8. It shares no
code with the Rust crates.

## Build it and run the cases

```sh
sh build.sh
CHIPS_BIN="$PWD/chips" cargo test -p chips --test days
```

`build.sh` needs Clang 16 or newer. It uses Blood 0.0.28, and gets it from GitHub when you do not have
it. The pipeline runs `build.sh` too.

The tests of the small parts, from this folder:

```sh
blood test
```

## The files

| File | What it has |
|---|---|
| `text.blood` | The limits of an id, a fingerprint and a title |
| `documents.blood` | The readers and writers of a requirement, evidence and a receipt |
| `signature.blood` | The SSH signature, the list of signers, and the one function that says yes |
| `files.blood` | The only code that opens a file |
| `commands.blood` | One function for each command |
| `main.blood` | The command line |

The first three open no file and print nothing.

## What you must trust

**Do not use this build for real signatures.** SHA-256, SHA-512 and Ed25519 come from `std.crypto` of
Blood. Its authors say that it is early and that nobody audited it. Blood also has bindings to AWS-LC,
which is audited, but the bindings are not. They need C code and a download from another host, so this
build does not use them. To change it, change `who_signed` in `signature.blood`.

This build refuses some signatures that `ssh-keygen` accepts, such as one with an `S` that is too
large. The requirement permits that. The other direction is never permitted.

The Kani proofs in `days/` are for the Rust build. They say nothing about this one.
