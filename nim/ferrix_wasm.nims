# Compiler switches for building a ferrixd plugin with Nim. In your plugin
# directory's config.nims:
#
#   include "path/to/ferrixd-plugin-sdk/nim/ferrix_wasm.nims"
#
# then `nim c -o:plugin.wasm plugin.nim`. Needs `zig` on PATH (or $ZIG) as
# the C compiler/linker. Nim allocates through malloc (`-d:useMalloc`), served
# by the small allocator in ferrix_rt.c.
import std/os

const sdkDir = currentSourcePath().parentDir

switch("cpu", "wasm32")
switch("os", "any")
switch("mm", "arc")
switch("threads", "off")
switch("exceptions", "goto")
switch("noMain", "on")
switch("define", "noSignalHandler")
switch("define", "useMalloc")
switch("define", "danger")
switch("opt", "speed")
switch("cc", "clang")
switch("clang.exe", sdkDir / "zigcc")
switch("clang.linkerexe", sdkDir / "zigcc")
switch("path", sdkDir)
switch("passC", "-mbulk-memory")
switch("passL", "-nostdlib -Wl,--no-entry -Wl,-z,stack-size=262144 -Wl,--strip-debug -mbulk-memory -O2 " & (sdkDir / "ferrix_rt.c"))
