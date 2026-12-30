#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
# Check the actual installed contrib libraries before exporting either program.
set -euo pipefail
prefix=$(realpath "${1:?compiled contrib directory}")
here=$(cd -- "$(dirname -- "$0")/../.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export PKG_CONFIG_LIBDIR="$prefix/lib/pkgconfig:$prefix/lib64/pkgconfig"
unset PKG_CONFIG_PATH
[[ $(pkg-config --modversion dav1d) == 1.6.0 ]]
[[ $(pkg-config --modversion dovi) == 3.5.0 ]]
printf 'Contrib versions: dav1d=%s dovi=%s vpl-api=%s\n' \
    "$(pkg-config --modversion dav1d)" "$(pkg-config --modversion dovi)" "$(pkg-config --modversion vpl)"
# Upstream's metadata-only test fixture is part of the checked libdovi archive.
mapfile -t fixtures < <(find "$prefix/libdovi" -type f -path '*/assets/hevc_tests/regular_rpu_mel.bin')
[[ ${#fixtures[@]} == 1 ]]
# shellcheck disable=SC2046
cc -std=c11 -Wall -Wextra -Werror "$here/tests/dovi-smoke.c" \
    $(pkg-config --static --cflags --libs dovi) -o "$tmp/dovi-smoke"
timeout 30 "$tmp/dovi-smoke" "${fixtures[0]}"
