#!/bin/sh
# Builds chips from the Blood code in `blood/`, and puts it at `./chips`. The pipeline runs this file.
#
# It uses Blood 0.0.28 when `blood` is on the PATH. If not, it gets that version from its release on
# GitHub, checks the fingerprint of the archive, and keeps it in `target/`. Blood needs Clang 16 or
# newer.
set -eu
cd "$(dirname "$0")"
version=0.0.28
if [ "$(BLOOD_TOOLCHAIN=local blood --version 2>/dev/null | cut -d ' ' -f 2)" = "$version" ]; then
  blood=blood
else
  case "$(uname -sm)" in
    "Linux x86_64") host=linux-x86_64 sum=6722f48ec0407017595c0539682077132385607710f1657e3766884a6483365b ;;
    "Linux aarch64") host=linux-arm64 sum=657610f36a2c0b04148a651f2f1308f58ef304e11f2991a4b7e0ad2207db1bce ;;
    "Darwin arm64") host=macos-arm64 sum=67037f4b13d6e8eacfd9f320dac2a02f9f6fe393263bed06d02ba281db2d9ee1 ;;
    *) echo "build.sh: Blood has no release for $(uname -sm)" >&2; exit 1 ;;
  esac
  home=$PWD/target/blood-$version
  blood=$home/blood
  if [ ! -x "$blood" ]; then
    mkdir -p target
    new=$(mktemp -d "$PWD/target/blood-new.XXXXXX")
    archive=$new/blood.tar.gz
    curl -fsSL --retry 3 -o "$archive" \
      "https://github.com/anomalyco/blood/releases/download/v$version/blood-$version-$host.tar.gz"
    if command -v sha256sum >/dev/null; then found=$(sha256sum "$archive"); else found=$(shasum -a 256 "$archive"); fi
    if [ "${found%% *}" != "$sum" ]; then
      echo "build.sh: the archive of Blood has another fingerprint: ${found%% *}" >&2
      exit 1
    fi
    mkdir "$new/files"
    tar -xzf "$archive" -C "$new/files"
    mv "$new/files" "$home"
    rm -r "$new"
  fi
fi
cd blood
BLOOD_TOOLCHAIN=local "$blood" build chips.main -o ../chips
