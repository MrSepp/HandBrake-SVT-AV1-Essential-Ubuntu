#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
set -euo pipefail
dir=$(realpath "${1:?candidate directory}")
logs=${2:?diagnostic directory}
here=$(cd -- "$(dirname -- "$0")" && pwd)
mkdir -p "$logs"
export LC_ALL=C
for bin in ghb HandBrakeCLI; do
    exe="$dir/$bin"
    [[ -s $exe && -x $exe && ! -L $exe ]]
    readelf -h "$exe" > "$logs/$bin.compile-elf.log"
    grep -F 'Advanced Micro Devices X86-64' "$logs/$bin.compile-elf.log"
    readelf -W -d "$exe" > "$logs/$bin.compile-dynamic.log"
    readelf -W -l "$exe" > "$logs/$bin.compile-segments.log"
    ldd -r "$exe" > "$logs/$bin.compile-ldd.log" 2>&1
    if grep -E 'RPATH|RUNPATH|libSvtAv1Enc' "$logs/$bin.compile-dynamic.log" ||
       grep -Ei 'not found|undefined symbol' "$logs/$bin.compile-ldd.log" ||
       grep -Eq 'GNU_STACK.*RWE' "$logs/$bin.compile-segments.log"; then
        echo "Immediate binary validation failed: $bin" >&2
        exit 1
    fi
done
python3 "$here/fork-about.py" check "$dir/ghb" | tee "$logs/compile-about.log"
# This does not substitute for the clean runtime dependency gate.
"$dir/HandBrakeCLI" --version | tee "$logs/compile-version.log"
