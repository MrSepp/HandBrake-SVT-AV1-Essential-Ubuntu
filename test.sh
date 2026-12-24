#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
set -euo pipefail
here=$(cd -- "$(dirname -- "$0")" && pwd)
# shellcheck source=versions.env
source "$here/versions.env"
bin=$(realpath "${1:?expected a directory with ghb and HandBrakeCLI}")
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
cd "$tmp"
export XDG_CONFIG_HOME="$tmp/config" XDG_CACHE_HOME="$tmp/cache" LC_ALL=C
mkdir "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME"
unset SVT_LOG SVT_LOG_FILE
for app in ghb HandBrakeCLI; do
    test -x "$bin/$app"
    readelf -h "$bin/$app" | grep 'Advanced Micro Devices X86-64'
    ldd "$bin/$app" > "$app.deps"
    echo "Runtime dependencies of $app:"
    cat "$app.deps"
    readelf -d "$bin/$app" | grep NEEDED
    if grep -Ei 'not found|libSvtAv1Enc' "$app.deps"; then exit 1; fi
done
timeout 30 xvfb-run -a "$bin/ghb" --help > ghb-help
grep -F -- '--preset' ghb-help
"$bin/HandBrakeCLI" --version | tee cli-version
grep -Fx "HandBrake $HANDBRAKE_VERSION" cli-version
ffmpeg -v error -f lavfi -i 'testsrc2=size=480x272:rate=24:duration=2' -c:v ffv1 input.mkv
args=(--no-stdin --min-duration 0 -i input.mkv -a none --crop-mode none
      --encoder-preset 4 --encoder-tune vq -q 30 --cfr -r 24)
opts='tune=0:keyint=250:aq-mode=2:sharpness=1:enable-restoration=1:spy-rd=1:noise-norm-strength=1:hbd-mds=1:chroma-qm-max=14:qp-scale-compress-strength=1.5:qm-min=2'
for depth in 8 10; do
    encoder=svt_av1
    fmt=yuv420p
    if [[ $depth == 10 ]]; then encoder=svt_av1_10bit; fmt=yuv420p10le; fi
    log="$depth.log"
    if ! timeout 180 "$bin/HandBrakeCLI" "${args[@]}" -e "$encoder" -x "$opts" -o "$depth.mkv" >"$log" 2>&1; then
        cat "$log"; exit 1
    fi
    cat "$log"
    grep -F "encsvtav1: PSYEX v$PSYEX_VERSION (revision ${PSYEX_REVISION:0:8}," "$log"
    grep -Ei 'asm level selected.*(ss[e0-9]|avx|sse)' "$log"
    if grep -Ei 'error parsing option|Svt\[error\]' "$log"; then exit 1; fi
    ffprobe -v error -count_frames -select_streams v:0 -show_entries stream=codec_name,pix_fmt,nb_read_frames -of default=nw=1 "$depth.mkv" > stream.txt
    grep -Fx 'codec_name=av1' stream.txt
    grep -Fx "pix_fmt=$fmt" stream.txt
    grep -Fx 'nb_read_frames=48' stream.txt
    ffmpeg -v error -xerror -i "$depth.mkv" -f null -
done
# Regression: an invalid PSYEX value must not be silently ignored.
status=0
timeout 60 "$bin/HandBrakeCLI" "${args[@]}" -e svt_av1_10bit -x 'spy-rd=0.5' -o bad.mkv >bad.log 2>&1 || status=$?
if (( status == 0 || status >= 124 )); then cat bad.log; exit 1; fi
grep -F 'error parsing option spy-rd' bad.log
