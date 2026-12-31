#!/bin/sh
# Builds ./chips with the Rattle compiler, with no proofs. RATTLE is the folder rattle/ of a clone of
# https://github.com/anthropics/rattle, after ./bootstrap.sh ended there.
#
# Nobody has run this script yet. See README.md.
set -eu
cd "$(dirname "$0")/.."
: "${RATTLE:?give the folder rattle/ of a clone of anthropics/rattle}"
library=$RATTLE/library

"$RATTLE/build/rattle" build --unproved --crate-name chips --output chips \
    --library-crates core,os,access,heap,global,alloc,std \
    "core=$library/core/src/lib.rt" \
    "os=$library/os/src/lib.rt,core" \
    "access=$library/access/src/lib.rt,core,os" \
    "global=$library/global/src/lib.rt,core" \
    "alloc=$library/alloc/src/lib.rt,core,global" \
    "heap=$library/heap/src/lib.rt,core,access,os" \
    "std=$library/std/src/lib.rt,core,access,alloc,global,heap,os" \
    "parts=rattle/parts/src/lib.rt,core,std" \
    "chips=rattle/chips/src/main.rt,core,std,parts"
