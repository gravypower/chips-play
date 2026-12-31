# chips in Rust

This is a build of chips in Rust, for days 0 to 8. `crates/chips-core` decides, and this crate has the
command line and opens the files.

```sh
cargo run -p chips -- --help
cargo test -p chips --test days
```

## What it assumes

Another compiler, other options or another computer can break these. The cases find most of that.

- **Rust is 1.88 or newer.** `sha2` asks for that.
- **`verify_strict` of `ed25519-dalek` refuses a second form of a number and a key of a small order.** The
  other check, `verify`, accepts signatures that `ssh-keygen` refuses. chips does not check these again.
- **The versions are those of `Cargo.lock`.** A new version of `sha2` or `ed25519-dalek` needs a new look.
- **A `str` is always UTF-8, and an `OsString` can have anything.** So the names of files stay an `OsString`.
- **`str` sorts in the order of its bytes.** `hash-list` needs that.
- **A length of 32 bits fits in a `usize`.** If not, chips says that a part is cut off.
- **`O_NONBLOCK` is there on each Unix, and then to open a pipe does not wait.** On Windows, chips looks at
  the name first. Somebody can put another file there in between, and nobody tested that part.
- **Rust turns a write to a closed pipe into an error**, and does not end the program.
- **Standard output is open.** When it is closed before the start, the library of Rust opens `/dev/null` in its place.
  Then chips cannot see that nobody gets the answer, and it ends with 0. For a full disk or a reader
  that is gone, it ends with 3.
