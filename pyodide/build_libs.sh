#!/usr/bin/env bash
# Builds the EPANET 2.3 and EPANET-MSX 2.0 libraries for Pyodide (Python in
# the browser), as epyt/libraries/emscripten/libepanet2.so.
#
# Both toolkits go into one WebAssembly side module: EPANET-MSX works on
# the network that EPANET has open, so the two must share EPANET's state,
# and one library loaded by both epanetapi and epanetmsxapi does that.
#
# Needs emcc of the Emscripten version the Pyodide release was built with
# (Pyodide 314.0.x: Emscripten 5.0.3), e.g. from an emsdk:
#   ./emsdk install 5.0.3 && ./emsdk activate 5.0.3 && source ./emsdk_env.sh
#
# Usage: bash pyodide/build_libs.sh
#   EPANET_SRC / MSX_SRC: use these source checkouts instead of cloning.
set -euo pipefail
cd "$(dirname "$0")/.."

EPANET_REPO=https://github.com/OpenWaterAnalytics/EPANET.git
EPANET_REV=66366b5a89340aded0f00a933e22c867466de98b  # dev, CODEVERSION 20306
MSX_REPO=https://github.com/USEPA/EPANETMSX.git
MSX_REV=85a303dca05859389eced63fabd5ea145c096333     # EPANET-MSX 2.0.0

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

checkout() { # repo rev dir
  git init -q "$3"
  git -C "$3" fetch -q --depth 1 "$1" "$2"
  git -C "$3" checkout -q FETCH_HEAD
}

if [ -z "${EPANET_SRC:-}" ]; then
  EPANET_SRC="$WORK/epanet"
  checkout "$EPANET_REPO" "$EPANET_REV" "$EPANET_SRC"
fi
if [ -z "${MSX_SRC:-}" ]; then
  MSX_SRC="$WORK/msx"
  checkout "$MSX_REPO" "$MSX_REV" "$MSX_SRC"
fi
MSX_C="$MSX_SRC/src"
MSX_INC="$MSX_SRC/include"
if [ -d "$MSX_SRC/src/solver" ]; then  # the upstream layout
  MSX_C="$MSX_SRC/src/solver"
  MSX_INC="$MSX_C/include"
fi

# WebAssembly traps when a function is called through a prototype that does
# not match its definition: two of EPANET-MSX's do not (declared returning
# char* or int, defined returning nothing).
mkdir -p "$WORK/msxsrc"
cp "$MSX_C"/*.c "$MSX_C"/*.h "$WORK/msxsrc/" 2>/dev/null || cp "$MSX_C"/*.c "$WORK/msxsrc/"
sed -i -E 's/^[a-z]+\*? +MSXerr_writeMathErrorMsg\(void\);/void   MSXerr_writeMathErrorMsg(void);/' "$WORK/msxsrc/msxqual.c"
sed -i -E 's/^[a-z]+\*? +MSXproj_close\(void\);/void   MSXproj_close(void);/' "$WORK/msxsrc/msxtoolkit.c"
grep -q '^void *MSXerr_writeMathErrorMsg' "$WORK/msxsrc/msxqual.c"
grep -q '^void *MSXproj_close' "$WORK/msxsrc/msxtoolkit.c"

OBJ="$WORK/obj"
mkdir -p "$OBJ"
CFLAGS=(-O2 -fPIC -w -DDLLEXPORT= -DMSXDLLEXPORT= -I"$EPANET_SRC/include" -I"$EPANET_SRC/src")

for f in "$EPANET_SRC"/src/*.c "$EPANET_SRC"/src/util/*.c; do
  emcc "${CFLAGS[@]}" -c "$f" -o "$OBJ/epanet_$(basename "$f" .c).o"
done
# EPANET-MSX, with the one global whose name EPANET also uses renamed, and
# <stdlib.h> everywhere (msxout.c includes it only on macOS).
for f in "$WORK"/msxsrc/*.c; do
  emcc "${CFLAGS[@]}" -I"$MSX_INC" -I"$WORK/msxsrc" -DQ_STAGNANT=MSX_Q_STAGNANT \
    -include stdlib.h \
    -c "$f" -o "$OBJ/msx_$(basename "$f" .c).o"
done

OUT=epyt/libraries/emscripten
mkdir -p "$OUT"
emcc -O2 -sSIDE_MODULE=1 "$OBJ"/*.o -o "$OUT/libepanet2.so"
ls -la "$OUT"
