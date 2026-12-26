# Corresponding source

The four published HandBrake 1.12.0 builds (PSYEX 2.1/4.1 and Essential 7.1/7.3) share a [corresponding-source archive](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/releases/download/v1.12.0-essential4.3.1-fast-build.7.3/corresponding-source-handbrake-1.12.0-builds-2.1-4.1-7.1-7.3.tar.gz), linked from each release. It is not a binary download.

- 14 original pinned source archives: HandBrake, both SVT variants and contrib dependencies.
- 89 Rust registry source packages checked against the libdovi lockfile.
- Original per-release build scripts, patches, workflow files, version pins, dependency lists and license; original upstream licenses are included in their archives.
- `SOURCE-INDEX.md`, `sources.json`, `build-recipes.json` and `SHA256SUMS` inside the archive document provenance and file checksums.

Archive SHA-256: `c66b8f7665a4bdb727017b6ebe221824faac3c4588d8ed347c0178707d680fec` (89,448,938 bytes). Every listed file was hash-checked after packaging. The original executable assets and their checksums have not changed. The collection follows the original build logs and pinned archives; it does not assert bit-identical rebuilding across toolchain versions. Ubuntu system dependencies are recorded separately and are not shipped with the binaries.

The GPL-2.0 license is in [COPYING](COPYING). For new binary releases, verify and supply the relevant corresponding source with the same access as the binaries before publication. GitHub's automatic source archives alone do not include external sources. Report missing source material to the maintainer.

For Build 8.0 and later the workflow captures the exact downloaded original archives, checks them against `docs/source-inputs.json`, checks the actual libdovi lock and crate cache, includes the exact Git checkout as a tar archive, and links the compiled program hashes to the source archive. CI verifies the source package before and after independent runtime validation; release publishing verifies the uploaded source bytes. The source-only asset is separate from the three program assets.
