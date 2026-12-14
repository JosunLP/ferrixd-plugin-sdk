#!/usr/bin/env bash
# Download the compilers the examples are tested with into .toolchains/
# (Linux x86_64). Rust, clang/wasm-ld, Go and Node come from the system.
# Prints `export PATH=…` lines for the tools it installed.
set -euo pipefail
cd "$(dirname "$0")/.."
T=${TOOLCHAINS:-$PWD/.toolchains}
mkdir -p "$T"
cd "$T"

ZIG_VERSION=0.17.1
TINYGO_VERSION=0.40.1
NIM_SERIES=latest-version-2-2
LDC_VERSION=1.41.0
ODIN_RELEASE=dev-2025-12
C3_VERSION=0.7.8
AS_VERSION=0.28.21

fetch() { curl -fsSL --retry 3 -o "$2" "$1"; }

if [ ! -x zig/ziglang/zig ]; then
  echo "zig $ZIG_VERSION (PyPI wheel)" >&2
  python3 -m pip download --quiet --no-deps --dest zigwheel "ziglang==$ZIG_VERSION"
  python3 -m zipfile -e zigwheel/*.whl zig
  chmod +x zig/ziglang/zig
  rm -rf zigwheel
fi

if [ ! -x tinygo/bin/tinygo ]; then
  echo "tinygo $TINYGO_VERSION" >&2
  fetch "https://github.com/tinygo-org/tinygo/releases/download/v$TINYGO_VERSION/tinygo$TINYGO_VERSION.linux-amd64.tar.gz" tinygo.tgz
  tar xzf tinygo.tgz && rm tinygo.tgz
fi

if ! ls -d nim-*/bin >/dev/null 2>&1; then
  echo "nim ($NIM_SERIES)" >&2
  fetch "https://github.com/nim-lang/nightlies/releases/download/$NIM_SERIES/linux_x64.tar.xz" nim.tar.xz
  tar xJf nim.tar.xz && rm nim.tar.xz
fi

if [ ! -x "ldc2-$LDC_VERSION-linux-x86_64/bin/ldc2" ]; then
  echo "ldc $LDC_VERSION" >&2
  fetch "https://github.com/ldc-developers/ldc/releases/download/v$LDC_VERSION/ldc2-$LDC_VERSION-linux-x86_64.tar.xz" ldc.tar.xz
  tar xJf ldc.tar.xz && rm ldc.tar.xz
fi

if ! ls -d odin/*/odin >/dev/null 2>&1; then
  echo "odin $ODIN_RELEASE" >&2
  fetch "https://github.com/odin-lang/Odin/releases/download/$ODIN_RELEASE/odin-linux-amd64-$ODIN_RELEASE.tar.gz" odin.tgz
  mkdir -p odin && tar xzf odin.tgz -C odin && rm odin.tgz
fi

if [ ! -x c3/c3/c3c ]; then
  echo "c3 $C3_VERSION" >&2
  fetch "https://github.com/c3lang/c3c/releases/download/v$C3_VERSION/c3-linux.tar.gz" c3.tgz
  mkdir -p c3 && tar xzf c3.tgz -C c3 && rm c3.tgz
fi

if [ ! -x node_modules/.bin/asc ]; then
  echo "assemblyscript $AS_VERSION" >&2
  [ -f package.json ] || echo '{"private":true}' > package.json
  npm install --silent --no-audit --no-fund "assemblyscript@$AS_VERSION"
fi

NIM_DIR=$(ls -d "$T"/nim-*/ | head -1)
ODIN_DIR=$(dirname "$(ls "$T"/odin/*/odin | head -1)")
echo "export ZIG=$T/zig/ziglang/zig"
echo "export PATH=$T/zig/ziglang:$T/tinygo/bin:${NIM_DIR}bin:$T/ldc2-$LDC_VERSION-linux-x86_64/bin:$ODIN_DIR:$T/c3/c3:$T/node_modules/.bin:\$PATH"
