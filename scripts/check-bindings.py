#!/usr/bin/env python3
"""Check that every SDK binds every host import listed in spec/abi.json.

Each SDK declares the raw `ferrix` imports in its own syntax; this finds the
declared import names per language and reports missing or unknown ones, so a
new host function cannot be added to the spec without reaching every SDK.
Run from anywhere: python3 scripts/check-bindings.py
"""
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
SPEC = json.loads((ROOT / "spec/abi.json").read_text())
WANTED = set(SPEC["imports"])

# language: (file, regex capturing the import name)
SDKS = {
    "rust": ("rust/src/lib.rs", r"pub fn (\w+)\("),  # inside `mod raw` (checked below)
    "c": ("c/ferrix.h", r"^FERRIX_IMPORT\((\w+)\)"),
    "zig": ("zig/ferrix.zig", r'extern "ferrix" fn (\w+)\('),
    "go": ("go/ferrix/raw.go", r"//go:wasmimport ferrix (\w+)"),
    "assemblyscript": ("assemblyscript/assembly/raw.ts", r'@external\("ferrix", "(\w+)"\)'),
    "nim": ("nim/ferrix.nim", r'import_name\(\\"(\w+)\\"\)'),
    "d": ("d/source/ferrix/raw.d", r'"wasm-import-name", "(\w+)"'),
    "odin": ("odin/ferrix/ferrix.odin", r'@\(link_name="(\w+)"\) raw_'),
    "c3": ("c3/ferrix.c3", r'@wasm\("ferrix", "(\w+)"\)'),
    "mockhost": ("tools/mockhost/src/lib.rs", r'^\s*\("(\w+)", (?:None|Some)'),
}


def declared(lang, text, pattern):
    if lang == "rust":
        # only the wasm32 `extern` block of `mod raw`
        block = text.split('#[link(wasm_import_module = "ferrix")]', 1)[1].split("\n}\n", 1)[0]
        return set(re.findall(pattern, block))
    return set(re.findall(pattern, text, re.M))


def main():
    ok = True
    for lang, (path, pattern) in SDKS.items():
        names = declared(lang, (ROOT / path).read_text(), pattern)
        missing, extra = sorted(WANTED - names), sorted(names - WANTED)
        status = "ok" if not missing and not extra else "MISMATCH"
        print(f"{lang:15} {len(names):2}/{len(WANTED)} {status}")
        if missing:
            print(f"  missing: {', '.join(missing)}")
        if extra:
            print(f"  not in spec: {', '.join(extra)}")
        ok &= not missing and not extra
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
