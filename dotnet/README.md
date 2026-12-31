# chips in .NET

This is a build of chips in C#, for days 0 to 8. It shares no code with the Rust crates.

## Build it and run the cases

```sh
sh build.sh
CHIPS_BIN="$PWD/chips" cargo test -p chips --test days
```

`build.sh` needs the SDK of .NET 10. The program is in `target/dotnet`, and `./chips` is a link to it.
The pipeline runs `build.sh` too.

The tests of the small parts, from this folder:

```sh
dotnet test Chips.slnx
```

## The projects

| Project | What it has |
|---|---|
| `src/Chips.Core` | The part that you must trust: the readers of each document, and the one method that says yes to a signature. It opens no file and prints nothing. |
| `src/Chips` | The command line, one method for each command, and the only code that opens a file |
| `tests/Chips.Core.Tests` | The tests of `Chips.Core` |

## What the core depends on

| Package | Version | Why |
|---|---|---|
| `NSec.Cryptography` | 26.4.0 | .NET 10 has no Ed25519. NSec calls libsodium, and we do not write our own cryptography. |

SHA-256 and SHA-512 come from .NET. The lock files hold the hash of each package, and `build.sh` refuses
another one.

This build refuses some signatures that `ssh-keygen` accepts, such as one with an `S` that is too
large. The requirement permits that. The other direction is never permitted.

## Linux and other systems

On Linux, `Native.cs` calls the system for three things that .NET does in another way. It opens a pipe
and does not wait, it keeps a name that is not UTF-8, and it sees that the reader of the output is gone.

Windows and macOS use only .NET. Nobody tested chips there yet, and on macOS it waits when you give it
a pipe. `build.sh` makes a link, so on Windows use `dotnet publish`.

## What it assumes

Another compiler, other options or another computer can break these. The cases find most of that.

- **.NET 10 is there when chips runs**, and not only when you build it. `./chips` is a link, so it also
  needs the folder `target/dotnet`.
- **SHA-256 and SHA-512 come from the system.** On Linux, .NET calls the library of OpenSSL, so that must
  be there. libsodium comes with the package.
- **A `string` has UTF-16, and never the bytes of a file.** So chips checks the UTF-8 first, and keeps the
  names of files as bytes.
- **.NET puts U+FFFD where a word is not UTF-8.** Only then, chips reads the words from
  `/proc/self/cmdline`.
- **Comparisons are `Ordinal`, and the culture is the invariant one.** Without that, the language of the
  computer can change what is the same text.
- **`Convert.TryFromBase64String` permits more than chips does.** So chips writes the bytes as base64
  again and compares.
- **`PublicKey.TryImport` and `Verify` of NSec refuse what libsodium refuses.** chips does not check the
  key and the numbers of the signature again.
- **The numbers in `Native.cs` are those of Linux on x86-64 and arm64**: the options of `open`, and the
  place of the type in what `statx` gives. `statx` needs Linux 4.11 or newer.

The Kani proofs in `days/` are for the Rust build. They say nothing about this one.
