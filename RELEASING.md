# Releasing

A release is a published GitHub Release with the tag `vX.Y.Z`. Publishing it
starts [`release.yml`](.github/workflows/release.yml), which:

1. refuses the release unless the tag, `[workspace.package] version` in
   `Cargo.toml`, `assemblyscript/package.json` and a `## [X.Y.Z]` section in
   `CHANGELOG.md` all agree;
2. installs every toolchain, builds all demo plugins and runs the
   conformance scenario (`STRICT=1 scripts/test-all.sh`);
3. builds `ferrix-mockhost` for x86_64/aarch64 Linux, Apple Silicon macOS
   and x86_64 Windows;
4. attaches the binaries, one archive per SDK (`scripts/package-sdks.sh`; the
   Rust SDK as its packaged `.crate`),
   `demo-plugins.tar.gz` and `SHA256SUMS` to the release;
5. tags the Go module as `go/vX.Y.Z` (it lives in `go/`, so
   `go get github.com/ferrixd/ferrixd-plugin-sdk/go@vX.Y.Z` needs that tag).

A `workflow_dispatch` run of the workflow builds everything without
uploading anything: use it as a dry run.

## Checklist

```sh
# 1. Bump the version in both places, then refresh Cargo.lock.
$EDITOR Cargo.toml assemblyscript/package.json
cargo check --workspace

# 2. Record what changed: move [Unreleased] into a new ## [X.Y.Z] — date section.
$EDITOR CHANGELOG.md

# 3. Run the gates CI runs.
cargo fmt --all --check
cargo clippy --workspace --all-targets -- -D warnings
eval "$(scripts/install-toolchains.sh)" && STRICT=1 scripts/test-all.sh
cargo publish --dry-run -p ferrixd-plugin
cargo publish --dry-run -p ferrix-mockhost

# 4. Merge to main, then publish the release (this tags main's HEAD).
gh release create vX.Y.Z --title "ferrixd-plugin-sdk vX.Y.Z" \
  --notes-file <(awk '/^## \[X.Y.Z\]/{f=1;next} /^## \[|^\[/{f=0} f' CHANGELOG.md)

# 5. Optional: publish the packages (needs your registry credentials).
cargo publish -p ferrixd-plugin
cargo publish -p ferrix-mockhost
(cd assemblyscript && npm publish)
```

## Versioning

[Semantic versioning](https://semver.org/). Within 1.x:

- every SDK keeps its public API source-compatible; additions are minor
  releases, fixes patch releases;
- the SDKs track ferrixd **plugin ABI 4**. Support for a newer ABI that stays
  backward compatible (new imports or hooks) arrives in a minor release; an
  ABI that breaks plugins would mean a new major version of this SDK;
- `ferrix-mockhost`'s commands and its JSON output only gain fields.
