#!/bin/sh
# Builds ./chips from the same source with rustc. Without the lines that only Rattle knows, it is Rust.
# This tests what the code does. It says nothing about Rattle.
set -eu
cd "$(dirname "$0")/.."
out=target/rattle
for crate in parts chips; do
    mkdir -p "$out/$crate"
    for file in rattle/$crate/src/*.rt; do
        sed -E '/^#!\[(dialect|targets)\(/d' "$file" > "$out/$crate/$(basename "$file" .rt).rs"
    done
done
rustc --edition 2024 -O -C overflow-checks=on --crate-type rlib --crate-name parts \
    -o "$out/libparts.rlib" "$out/parts/lib.rs"
rustc --edition 2024 -O -C overflow-checks=on --extern "parts=$out/libparts.rlib" \
    -o chips "$out/chips/main.rs"
