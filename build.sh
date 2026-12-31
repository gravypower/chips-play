#!/bin/sh
# Builds chips from the TypeScript code in `typescript/`, and puts it at `./chips`. The pipeline runs this
# file.
#
# It needs Node 20 or newer, with npm. The program itself is in `target/typescript`, and `./chips` is a
# link to it. The lock file makes sure that each package is the exact one.
set -eu
cd "$(dirname "$0")"
rm -rf target/typescript
# No package can run a script of its own here.
(cd typescript && npm ci --ignore-scripts --no-audit --no-fund && npm run build)
chmod +x target/typescript/src/main.mjs
ln -sf target/typescript/src/main.mjs chips
