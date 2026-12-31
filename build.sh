#!/bin/sh
# Builds chips from the COBOL code in `cobol/`, and puts it at `./chips`. The pipeline runs this file.
#
# It needs GnuCOBOL 3, on Linux with an x86-64 processor. In the pipeline it installs that itself.
set -eu
cd "$(dirname "$0")"
if [ "$(uname -sm)" != "Linux x86_64" ]; then
  echo "build.sh: this build is only for Linux on x86-64, and not for $(uname -sm)" >&2
  exit 1
fi
if ! command -v cobc >/dev/null; then
  if [ "${GITHUB_ACTIONS:-}" != true ]; then
    echo "build.sh: there is no cobc. On Debian or Ubuntu: sudo apt-get install gnucobol3" >&2
    exit 1
  fi
  sudo apt-get update -q
  sudo apt-get install -q -y --no-install-recommends gnucobol3
fi

# The code needs the first two: numbers that use all their bits, and CALLs that the linker finds. The
# warnings that -Wno-others and -w stop are about a CALL with one item two times, and about the C code
# that cobc makes.
out=$PWD/chips
cd cobol
cobc -x -fnotrunc -fstatic-call -O2 -Wno-others -A -w -o "$out" \
  CHIPS.COB LINUX.COB TEXT.COB EVIDENCE.COB SIGN.COB CURVE.COB HASH.COB
