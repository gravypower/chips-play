#!/bin/sh
# Builds chips from the assembly in `assembly/`, and puts it at `./chips`. The pipeline runs this file.
# It needs only an assembler and a linker (binutils), on Linux with an x86-64 processor.
set -eu
cd "$(dirname "$0")"
if [ "$(uname -sm)" != "Linux x86_64" ]; then
    echo "build.sh: this build is only for Linux on x86-64" >&2
    exit 1
fi
mkdir -p target/assembly
set --
for file in main system text hash signature curve; do
    as --64 --fatal-warnings -I assembly -o "target/assembly/$file.o" "assembly/$file.s"
    set -- "$@" "target/assembly/$file.o"
done
ld -static --fatal-warnings -o chips "$@"
