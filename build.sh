#!/bin/sh
# Builds chips from the QBasic code in `qbasic/`, and puts it at `./chips`. The pipeline runs this file.
#
# It gets FreeBASIC 1.10.1 from its release on SourceForge, checks the fingerprint of the archive, and
# keeps it in `target/`. It needs gcc and binutils, on Linux with an x86-64 processor.
set -eu
cd "$(dirname "$0")"
if [ "$(uname -sm)" != "Linux x86_64" ]; then
  echo "build.sh: this build is only for Linux on x86-64, and not for $(uname -sm)" >&2
  exit 1
fi
version=1.10.1
name=FreeBASIC-$version-ubuntu-22.04-x86_64
sum=aa966861f97d9be8b8619e4b3f0a453094b6133c3967a42ee0009fec601dd2e1
home=$PWD/target/$name
if [ ! -x "$home/bin/fbc" ]; then
  mkdir -p target
  new=$(mktemp -d "$PWD/target/freebasic-new.XXXXXX")
  curl -fsSL --retry 5 --retry-all-errors -o "$new/fbc.tar.xz" \
    "https://downloads.sourceforge.net/project/fbc/FreeBASIC-$version/Binaries-Linux/$name.tar.xz"
  echo "$sum  $new/fbc.tar.xz" | sha256sum --check --quiet
  tar -xJf "$new/fbc.tar.xz" -C "$new"
  # The linker looks for the name without the 6, which only the package for developers has.
  ln -s "$(ldconfig -p | sed -n 's/.*libtinfo\.so\.6 (.*x86-64.*=> //p' | head -n 1)" \
    "$new/$name/lib/freebasic/linux-x86_64/libtinfo.so"
  mv "$new/$name" "$home"
  rm -r "$new"
fi
"$home/bin/fbc" -lang qb -e -O 3 -x "$PWD/chips" qbasic/CHIPS.BAS
