#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
set -euo pipefail
here=$(cd -- "$(dirname -- "$0")" && pwd)
# shellcheck source=versions.env
source "$here/versions.env"
# shellcheck source=/dev/null
source /etc/os-release
if [[ $ID != ubuntu || $VERSION_ID != "$UBUNTU_VERSION" || $(uname -m) != x86_64 ]]; then
    echo "Build-Umgebung muss Ubuntu $UBUNTU_VERSION x86_64 sein. Alternativ GitHub Actions verwenden." >&2
    exit 1
fi
command -v cargo >/dev/null
command -v rustc >/dev/null
jobs=${JOBS:-$(nproc)}
[[ $jobs =~ ^[1-9][0-9]*$ ]] || exit 2
if (( jobs > 6 )); then jobs=6; fi
mode=${1:-}
[[ -z $mode || $mode == --compile-only ]]
out="$here/dist"
[[ $mode != --compile-only ]] || out="$here/candidate"
if [[ -e "$out" ]]; then echo "Ziel existiert bereits: $out. Vor einem neuen Lauf umbenennen." >&2; exit 1; fi
work=$(mktemp -d "${TMPDIR:-/tmp}/handbrake-essential.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
bash "$here/prepare.sh" "$work/build"
export PATH="$work/build/tools:$PATH"
export CARGO_BUILD_JOBS="$jobs"
if command -v ccache >/dev/null && [[ -d /usr/lib/ccache ]]; then
    export PATH="/usr/lib/ccache:$PATH"
    export CCACHE_BASEDIR="$work/build" CCACHE_COMPILERCHECK=content
    ccache --show-stats
fi
cd "$work/build/src"
./configure --enable-qsv --enable-gtk --enable-libdovi --disable-nvenc --disable-nvdec --lto=off
for feature in gtk qsv libdovi; do
    grep -Eq "^FEATURE[.]${feature}[[:space:]]*=[[:space:]]*1$" build/GNUmakefile
done
# Keep optimized SVT line tables for crash diagnostics. Do not select a Debug
# build (which would alter the encoder optimization settings).
make -C build -j"$jobs" GCC.args.strip=
bash "$here/.github/scripts/check-contrib.sh" build/contrib
if command -v ccache >/dev/null; then ccache --show-stats; fi
mkdir "$work/bin"
install -m 755 build/gtk/src/ghb build/HandBrakeCLI "$work/bin/"
python3 "$here/.github/scripts/fork-about.py" check "$work/bin/ghb"
if [[ $mode != --compile-only ]]; then
    bash "$here/test.sh" "$work/bin"
fi
mkdir "$out"
install -m 755 "$work/bin/ghb" "$work/bin/HandBrakeCLI" "$out/"
if [[ $mode == --compile-only ]]; then
    python3 "$here/.github/scripts/source-bundle.py" create \
        --work "$work/build" --cargo "${CARGO_HOME:-$HOME/.cargo}" \
        --package "$out/corresponding-source.tar.gz" --gui "$out/ghb" --cli "$out/HandBrakeCLI"
fi
(cd "$out" && sha256sum ghb HandBrakeCLI)
