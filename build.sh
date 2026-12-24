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
out="$here/dist"
if [[ -e "$out" ]]; then echo "Ziel existiert bereits: $out. Vor einem neuen Lauf umbenennen." >&2; exit 1; fi
work=$(mktemp -d "${TMPDIR:-/tmp}/handbrake-essential.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
bash "$here/prepare.sh" "$work/build"
export PATH="$work/build/tools:$PATH"
export CARGO_BUILD_JOBS="$jobs"
cd "$work/build/src"
./configure --enable-qsv --enable-gtk --enable-libdovi --disable-nvenc --disable-nvdec --lto=off
for feature in gtk qsv libdovi; do
    grep -Eq "^FEATURE[.]${feature}[[:space:]]*=[[:space:]]*1$" build/GNUmakefile
done
make -C build -j"$jobs"
mkdir "$work/bin"
install -m 755 build/gtk/src/ghb build/HandBrakeCLI "$work/bin/"
bash "$here/test.sh" "$work/bin"
mkdir "$out"
install -m 755 "$work/bin/ghb" "$work/bin/HandBrakeCLI" "$out/"
(cd "$out" && sha256sum ghb HandBrakeCLI)
