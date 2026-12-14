#!/usr/bin/env bash
# Build every SDK's demo plugin with the toolchains found on PATH, then run
# the shared conformance scenario against each build.
#
#   eval "$(scripts/install-toolchains.sh)"   # optional: fetch compilers
#   scripts/test-all.sh                       # build + test what is available
#   STRICT=1 scripts/test-all.sh              # fail when a toolchain is missing
set -uo pipefail
cd "$(dirname "$0")/.."
ROOT=$PWD
OUT=$ROOT/build
mkdir -p "$OUT"
ZIG=${ZIG:-zig}
export ZIG

python3 scripts/check-bindings.py || exit 1

cargo build --quiet --release -p ferrix-mockhost || exit 1
cargo test --quiet --workspace || exit 1
MOCK=$ROOT/target/release/ferrix-mockhost

built=()
skipped=()
failed=()

have() { command -v "$1" >/dev/null 2>&1; }

step() { # name, required tool, command...
  local name=$1 tool=$2
  shift 2
  if ! have "$tool"; then
    skipped+=("$name (no $tool)")
    return
  fi
  if (set -e; "$@") >"$OUT/$name.log" 2>&1; then
    built+=("$OUT/demo_$name.wasm")
  else
    failed+=("$name (build, see build/$name.log)")
  fi
}

build_rust() {
  rustup target add wasm32-unknown-unknown >/dev/null 2>&1 || true
  cargo build --quiet --release --target wasm32-unknown-unknown -p demo-rust
  cp target/wasm32-unknown-unknown/release/demo_rust.wasm "$OUT/demo_rust.wasm"
}

build_c() {
  clang --target=wasm32 -O2 -nostdlib -mbulk-memory -Wall -Wextra -Werror \
    -Wl,--no-entry -Wl,--export-dynamic -Wl,--strip-debug -Ic -o "$OUT/demo_c.wasm" examples/c/demo.c
}

build_cpp() {
  clang++ --target=wasm32 -std=c++17 -O2 -nostdlib -fno-exceptions -fno-rtti -mbulk-memory -Wall -Wextra -Werror \
    -Wl,--no-entry -Wl,--export-dynamic -Wl,--strip-debug -Ic -o "$OUT/demo_cpp.wasm" examples/cpp/demo.cpp
}

build_zig() {
  "$ZIG" build-exe -target wasm32-freestanding -fno-entry -rdynamic -O ReleaseSmall \
    --dep ferrix -Mroot=examples/zig/demo.zig -Mferrix=zig/ferrix.zig -femit-bin="$OUT/demo_zig.wasm"
  "$ZIG" test zig/ferrix.zig
}

build_go() {
  (cd go && go vet ./... && go test ./...)
  (cd examples/go && tinygo build -target=wasm-unknown -gc=precise -no-debug -o "$OUT/demo_go.wasm" .)
  "$MOCK" wire-start "$OUT/demo_go.wasm"
}

build_assemblyscript() {
  cd examples/assemblyscript
  mkdir -p node_modules
  ln -sfn ../../../assemblyscript node_modules/ferrixd-plugin
  asc assembly/index.ts --config asconfig.json --outFile "$OUT/demo_assemblyscript.wasm"
}

build_nim() {
  cd examples/nim
  nim c --hints:off -o:"$OUT/demo_nim.wasm" demo.nim
}

build_d() {
  ldc2 -mtriple=wasm32-unknown-unknown-wasm -betterC -O -release -mattr=+bulk-memory \
    -L--no-entry -L--export-dynamic -L--strip-all -Id/source -of="$OUT/demo_d.wasm" \
    examples/d/demo.d d/source/ferrix/package.d d/source/ferrix/raw.d
  rm -f "$OUT"/demo_d.o "$OUT"/*.o
}

build_odin() {
  odin build examples/odin -target:freestanding_wasm32 -no-entry-point -o:speed \
    -collection:ferrix=odin -out:"$OUT/demo_odin.wasm"
}

build_c3() {
  c3c compile --target wasm32 --no-entry --use-stdlib=no --link-libc=no -O3 \
    -o "$OUT/demo_c3" examples/c3/demo.c3 c3/ferrix.c3
}

step rust cargo build_rust
step c clang build_c
step cpp clang++ build_cpp
step zig "$ZIG" build_zig
step go tinygo build_go
step assemblyscript asc build_assemblyscript
step nim nim build_nim
step d ldc2 build_d
step odin odin build_odin
step c3 c3c build_c3

if [ ${#built[@]} -gt 0 ]; then
  "$MOCK" conformance "${built[@]}" || failed+=("conformance")
fi

echo
[ ${#skipped[@]} -gt 0 ] && printf 'skipped: %s\n' "${skipped[@]}"
[ ${#failed[@]} -gt 0 ] && printf 'FAILED: %s\n' "${failed[@]}"
if [ ${#failed[@]} -gt 0 ] || { [ "${STRICT:-0}" = 1 ] && [ ${#skipped[@]} -gt 0 ]; }; then
  exit 1
fi
echo "all ${#built[@]} builds pass the conformance scenario"
