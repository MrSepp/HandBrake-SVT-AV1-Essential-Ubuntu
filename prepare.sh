#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
set -euo pipefail
here=$(cd -- "$(dirname -- "$0")" && pwd)
# shellcheck source=versions.env
source "$here/versions.env"
dest=${1:?expected a new working directory}
mkdir -- "$dest"
cd -- "$dest"
fetch() {
    if [[ -n ${ARCHIVES:-} ]]; then
        cp -- "$ARCHIVES/$1" "$1"
    else
        curl --fail --location --silent --show-error --retry 4 --proto '=https' --proto-redir '=https' -o "$1" "$2"
    fi
    printf '%s  %s\n' "$3" "$1" | sha256sum --check -
}
psy=$PSYEX_REVISION
cpu=e649baaa95efeb61517c06cc783287d4942ffe0e
fetch source.tar.bz2 "https://github.com/HandBrake/HandBrake/releases/download/$HANDBRAKE_VERSION/HandBrake-$HANDBRAKE_VERSION-source.tar.bz2" 333af0e30046b5e1e1d5cdd81973f1fdb2a76a2265a85590d5cc74126369bd21
fetch psy2.tar.gz "https://codeload.github.com/BlueSwordM/svt-av1-psyex/tar.gz/$psy" 5670e68c34350f2e9fe5f7c44ccfde04a19bfec4c59c7228a77131cb0f169592
fetch cpu.zip "https://github.com/1480c1/cpuinfo/archive/$cpu.zip" d2cfc3b4120ad2f17a7c6cc43d0547ecfb9f375b7918d723d234100822aa490e
fetch cc.tar.gz https://github.com/lu-zero/cargo-c/releases/download/v0.10.28/cargo-c-x86_64-unknown-linux-musl.tar.gz debde8114216946e3f48cd8ec0c92e79734ec728baacd73e99d2889b56f18b3b
mkdir src tools
tar -xjf source.tar.bz2 -C src --strip-components=1
grep -qx 'HASH=d565485a636f021ae0807b0fa9ad765feac35bd3' src/version.txt
mkdir -p src/download
mv psy2.tar.gz "src/download/svt-av1-psyex-$psy.tar.gz"
python3 -m zipfile -e cpu.zip .
mv "cpuinfo-$cpu" src/cpuinfo
tar xzf cc.tar.gz -C tools cargo-capi cargo-cbuild cargo-cinstall
patch -d src -p1 --batch --forward --fuzz=0 < "$here/psyex.patch"
