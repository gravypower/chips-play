#!/bin/sh
# Builds chips from `brainfuck/chips.bf`, and puts it at `./chips`. The pipeline runs this file.
# It needs Python 3 and a C compiler, on Linux.
set -eu
cd "$(dirname "$0")"
mkdir -p target/brainfuck
python3 brainfuck/translate.py brainfuck/chips.bf > target/brainfuck/chips.c
"${CC:-cc}" -std=c11 -Wall -Wextra -O2 -Ibrainfuck target/brainfuck/chips.c brainfuck/host.c -o chips
