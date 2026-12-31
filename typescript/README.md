# chips in TypeScript

This is a build of chips in TypeScript, for days 0 to 8. It runs on Node, and it shares no code with the
Rust crates.

## Build it and run the cases

```sh
sh build.sh
CHIPS_BIN="$PWD/chips" cargo test -p chips --test days
```

`build.sh` needs Node 20 or newer, with npm. The program is in `target/typescript`, and `./chips` is a link
to it. The pipeline runs `build.sh` too.

The tests of the small parts, from this folder and after `npm ci`:

```sh
npm test
```

## The files

| File | What it has |
|---|---|
| `src/text.mts` | The limits that several documents share, and the reader of lines |
| `src/requirement.mts`, `src/evidence.mts` | The readers of a requirement, of evidence and of a receipt |
| `src/signature.mts` | The readers of a signature and of the signers, and the one function that says yes to a signature |
| `src/files.mts` | The only code that opens a file |
| `src/commands.mts` | One function for each command |
| `src/main.mts`, `src/stop.mts` | The command line, the output and the exit codes |
| `test/core.test.mts` | The tests of the first four files |

## What the program depends on

Only Node. SHA-256, SHA-512 and Ed25519 come from its module `node:crypto`, which calls OpenSSL. We do not
write our own cryptography.

npm brings two packages, and only for the build: `typescript` and `@types/node`. The lock file has the hash
of each one, and `build.sh` does not let a package run a script of its own.

This build refuses some signatures that `ssh-keygen` accepts, such as one with an `S` that is too large.
The requirement permits that. The other direction is never permitted.

## What it assumes

Another compiler, other options or another computer can break these. The cases find most of that.

About the language:

- **The types are gone when chips runs.** `tsc` checks them, and Node does not. So each word, file and
  document is checked by code too, and not only by a type.
- **A `string` has UTF-16, and never the bytes of a file.** So chips checks the UTF-8 first. The names of
  files stay bytes, in a `Buffer`, and `Buffer.compare` sorts them in the order of their bytes.
- **`toString("utf8")` keeps a byte order mark.** `TextDecoder` takes it away if you do not ask, so chips does
  not use it.
- **A long text can use up the stack of a regular expression.** The id is the only long text with a pattern
  that repeats in a repeat, so chips takes it apart first.

About Node:

- **Node 20 or newer is there when chips runs**, and not only when you build it. `./chips` starts the first
  `node` in the `PATH`. It is a link, so it also needs the folder `target/typescript`.
- **Nobody changes Node from outside.** `NODE_OPTIONS` can load other code into each program, and OpenSSL
  reads its own settings file. chips trusts both, as it trusts the system.
- **Node puts U+FFFD where a word is not UTF-8.** Only then, on Linux, chips reads the words from
  `/proc/self/cmdline`.
- **`Buffer.from(text, "base64")` permits more than chips does.** So chips writes the bytes as base64 again
  and compares.
- **`verify` with an Ed25519 key refuses what OpenSSL refuses.** chips does not check the key and the numbers
  of the signature again.
- **`readSync` gives 0 only at the end of a file**, and `writeSync` can write less than chips asks.
- **Standard output waits when the reader is slow.** When another program gives chips an output that does not
  wait, and it is full, chips ends with 3.
- **Standard output is open.** When it is closed before the start, Node opens `/dev/null` in its place. Then
  chips cannot see that nobody gets the answer, and it ends with 0. For a full disk or a reader that is
  gone, it ends with 3.

About the system:

- **`O_NONBLOCK` is there, and then to open a pipe does not wait.** Windows does not have it.
- **Only Linux is tested.** On macOS, chips cannot open a file with a name that is not UTF-8. On Windows, a
  link needs special rights, so start `node target/typescript/src/main.mjs` there.

## Do not trust it

An AI wrote this code, and no person has checked it yet. The Kani proofs in `days/` are for the Rust build.
They say nothing about this one.
