# chips in COBOL

This is a build of chips in COBOL, for days 0 to 8. The compiler is
[GnuCOBOL](https://gnucobol.sourceforge.io) 3. The code is in the old form, with columns 8 to 72.

## Build it and run the cases

```sh
sh build.sh
CHIPS_BIN="$PWD/chips" cargo test -p chips --test days
```

`build.sh` needs GnuCOBOL 3, on Linux with an x86-64 processor. On Debian or Ubuntu, that is the package
`gnucobol3`. The pipeline runs `build.sh` too, and there it installs the package. The program also needs
the library of GnuCOBOL when it runs.

## The files

| File | What it has |
|---|---|
| `CHIPS.COB` | The command line, and one paragraph for each command |
| `LINUX.COB` | The arguments, the files, the output and the exit code |
| `TEXT.COB` | UTF-8, lines, ids and titles |
| `EVIDENCE.COB` | The readers of a requirement, of evidence and of a receipt |
| `SIGN.COB` | Base64, SSH signatures, the list of signers, and the one program that says yes to a signature |
| `CURVE.COB` | Ed25519, in decimal |
| `HASH.COB` | SHA-256 and SHA-512, with tables |
| `*.CPY` | The records and the few statements that more than one program uses |

## What it assumes

Another compiler, other options or another computer can break these. The cases find most of that.

### About the numbers

- **A `BINARY-LONG` has 32 bits and starts again when it is too large.** The hashes need that. The option
  `-fnotrunc` is necessary: without it, the build works and the fingerprints are wrong.
- **A `BINARY-LONG` has its smallest byte first, and a `COMP` has its largest byte first.** `REDEFINES`
  takes the halves and the bytes of a word, and a `MOVE` between the two kinds turns the bytes around.
- **A `PIC 9(9) COMP` has 4 bytes**, and with `-fnotrunc` it holds each number that fits in them.
- **A `COMP-3` can have 38 digits.** The numbers of Ed25519 have parts of 26 digits.
- **A result inside a `COMPUTE` has no limit.** The product of two parts has 52 digits, and the rest of a
  hash has more than 90. GnuCOBOL is exact there. A compiler that keeps only 31 or 38 digits gives a
  wrong answer.
- **A division cuts off what is after the point**, unless the statement says `ROUNDED`.
- **A constant of level 78 is not safe above 64 bits.** GnuCOBOL 3.1.2 cut one off without a word. So the
  large numbers are fields with a `VALUE`.

### About the text

- **`=` adds spaces to the shorter text.** So `"hash"` is the same as `"hash "`. Each text here comes with
  its size, and `IS-SAME` compares the sizes first.
- **A text has a fixed size.** The limits are 1 MiB for a document, 6 MiB for the command line, 700,000
  arguments and 12,700 signers. Linux and the limit for a document do not permit more.
- **A part of a text with a size of 0 is not permitted.** The code checks the size before each one.
- **The characters are ASCII, and `<` compares their bytes.** On a mainframe with EBCDIC, both are wrong.

### About the programs

- **`WORKING-STORAGE` keeps its values between two `CALL`s.** The tables of `HASH.COB` are made one time.
- **All programs with an `EXTERNAL` record see the same one**, and it starts with zeros.
- **A subprogram can have an item two times in one `CALL`**, as in `USING P P A`. The programs of
  `CURVE.COB` read all they need of a part before they change it.
- **`CBL_XOR` and `CBL_AND` are there.** They are not in the COBOL standard. They come from Micro Focus,
  and GnuCOBOL has them too.

### About Linux

- **A `CALL` with a name in small letters goes to the C library.** It needs `-fstatic-call`. COBOL has
  files of its own, but it cannot see that one is a pipe or that the output is gone.
- **`/proc/self/cmdline` has the arguments.** `ACCEPT` loses the spaces at the end of one.
- **The type of a file is at byte 24 of what `fstat` gives**, and the numbers of the errors are those of
  Linux on x86-64.

To find an index that is outside a table, or a size of 0, build it with `-debug` in place of `-O2`.

## Do not trust it

The hashes and the Ed25519 here are our own code. `DD-sha2-does-the-hashing` and
`DD-ed25519-dalek-checks-signatures` say why that is a bad idea. No expert looked at it, and the Kani
proofs in `days/` say nothing about it.

It hashes about 20 MB in a second. A script calculated the constants, and wrote the statements in the two
`ONE-BIT` paragraphs of `HASH.COB`.
