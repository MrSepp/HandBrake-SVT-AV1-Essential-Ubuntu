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
    elif [[ -n ${ARCHIVE_CACHE:-} && -f "$ARCHIVE_CACHE/$1" ]] &&
         (cd "$ARCHIVE_CACHE" && printf '%s  %s\n' "$3" "$1" | sha256sum --check --status); then
        cp -- "$ARCHIVE_CACHE/$1" "$1"
    else
        curl --fail --location --silent --show-error --retry 4 --proto '=https' --proto-redir '=https' -o "$1" "$2"
    fi
    printf '%s  %s\n' "$3" "$1" | sha256sum --check -
    if [[ -n ${ARCHIVE_CACHE:-} ]]; then
        mkdir -p -- "$ARCHIVE_CACHE"
        cp -- "$1" "$ARCHIVE_CACHE/$1"
    fi
}
archive="SVT-AV1-Essential-${ESSENTIAL_TAG#v}.tar.gz"
fetch source.tar.bz2 "https://github.com/HandBrake/HandBrake/releases/download/$HANDBRAKE_VERSION/HandBrake-$HANDBRAKE_VERSION-source.tar.bz2" 333af0e30046b5e1e1d5cdd81973f1fdb2a76a2265a85590d5cc74126369bd21
fetch "$archive" "https://github.com/nekotrix/SVT-AV1-Essential/archive/refs/tags/$ESSENTIAL_TAG.tar.gz" 2df5ddc9ec9ef8b36318b9e32edeb051eed02bfa38166e7bfb84ed5727bd8c69
fetch cc.tar.gz https://github.com/lu-zero/cargo-c/releases/download/v0.10.28/cargo-c-x86_64-unknown-linux-musl.tar.gz debde8114216946e3f48cd8ec0c92e79734ec728baacd73e99d2889b56f18b3b
mkdir src tools
tar -xjf source.tar.bz2 -C src --strip-components=1
grep -qx 'HASH=d565485a636f021ae0807b0fa9ad765feac35bd3' src/version.txt
mkdir -p src/download
mv "$archive" "src/download/$archive"
tar xzf cc.tar.gz -C tools cargo-capi cargo-cbuild cargo-cinstall
patch -d src -p1 --batch --forward --fuzz=0 < "$here/upstream-fixes.patch"
patch -d src -p1 --batch --forward --fuzz=0 < "$here/contrib-updates.patch"
patch -d src -p1 --batch --forward --fuzz=0 < "$here/essential.patch"
patch -d src -p1 --batch --forward --fuzz=0 < "$here/hdr-metadata.patch"
patch -d src -p1 --batch --forward --fuzz=0 < "$here/hdr-luminance.patch"
patch -d src -p1 --batch --forward --fuzz=0 < "$here/fork-about.patch"
python3 "$here/.github/scripts/fork-about.py" header > src/gtk/src/essential-build-info.h
install -m 644 "$here/svt-alignment.patch" src/contrib/svt-av1/A03-essential-alignment.patch
