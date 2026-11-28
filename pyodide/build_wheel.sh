#!/usr/bin/env bash
# Builds the Pyodide wheel of epyt: the package with only the WebAssembly
# library (from pyodide/build_libs.sh) and Pyodide's platform tag, as
# micropip loads every .so a wheel holds (a Linux one would fail).
#
# Usage: bash pyodide/build_wheel.sh   ->  dist/epyt-<version>-py3-none-<platform>.whl
#   PYODIDE_PLATFORM: the Pyodide release's tag (pyodide-lock.json, "abi_version":
#   Pyodide 314.0.x is 2026_0)
set -euo pipefail
cd "$(dirname "$0")/.."
PLATFORM=${PYODIDE_PLATFORM:-pyemscripten_2026_0_wasm32}

[ -f epyt/libraries/emscripten/libepanet2.so ] || {
  echo "epyt/libraries/emscripten/libepanet2.so is missing: run pyodide/build_libs.sh" >&2
  exit 1
}

STAGE=$(mktemp -d)
trap 'rm -rf "$STAGE"' EXIT
cp setup.py README.md LICENSE.md MANIFEST.in pyproject.toml "$STAGE/"
# the package's files in git (not the *_temp files of earlier runs), without
# the other platforms' libraries, and the WebAssembly one
git ls-files epyt | grep -v -E '^epyt/libraries/(win|mac|glnx)/' | while read -r f; do
  mkdir -p "$STAGE/$(dirname "$f")"
  cp "$f" "$STAGE/$f"
done
mkdir -p "$STAGE/epyt/libraries/emscripten"
cp epyt/libraries/emscripten/libepanet2.so "$STAGE/epyt/libraries/emscripten/"

(cd "$STAGE" && python -m pip wheel --no-deps --no-build-isolation -q -w dist . 2>/dev/null \
  || uv build --wheel -q -o dist)
WHEEL=$(ls "$STAGE"/dist/epyt-*.whl)
python -m wheel tags --platform-tag "$PLATFORM" --remove "$WHEEL" >/dev/null 2>&1 \
  || uvx wheel tags --platform-tag "$PLATFORM" --remove "$WHEEL" >/dev/null
mkdir -p dist
cp "$STAGE"/dist/epyt-*-"$PLATFORM".whl dist/
ls -la dist/*"$PLATFORM".whl
