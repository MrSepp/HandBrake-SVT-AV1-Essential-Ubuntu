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
export XDG_CONFIG_HOME="$tmp/config" XDG_CACHE_HOME="$tmp/cache" LC_ALL=C.UTF-8
mkdir "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME"
unset SVT_LOG_FILE
export SVT_LOG=4 # Essential reports SIMD selection at debug level.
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
LC_ALL=de_DE.UTF-8 timeout 30 xvfb-run -a "$bin/ghb" --help > ghb-help-de
"$bin/HandBrakeCLI" --version | tee cli-version
grep -Fx "HandBrake $HANDBRAKE_VERSION" cli-version

# CLI normally leaves the C locale active. Emulate GTK main()'s setlocale(LC_ALL,"")
# in the real CLI process so the encoding test exercises the German numeric locale.
# This is test-only; no preload library or locale workaround is shipped.
cat > locale-test.c <<'C'
#include <locale.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
__attribute__((constructor)) static void activate_locale(void)
{
    if (!setlocale(LC_ALL, "") || strcmp(localeconv()->decimal_point, ","))
        exit(97);
    fprintf(stderr, "CI numeric locale: %s\n", localeconv()->decimal_point);
}
C
cc -shared -fPIC -o "$tmp/locale-test.so" locale-test.c
ffmpeg -v error -f lavfi -i 'testsrc2=size=480x272:rate=24:duration=2' -c:v ffv1 -pix_fmt yuv420p input.mkv
ffmpeg -v error -i input.mkv -c:v ffv1 -pix_fmt yuv420p10le input10.mkv
args=(--no-stdin --min-duration 0 -a none --crop-mode none
      --encoder-preset 4 --encoder-tune vq -q 30 --cfr -r 24)
opts='keyint=250:film-grain=0'
verify_video() {
    local output=$1 fmt=$2 frames=$3
    ffprobe -v error -count_frames -select_streams v:0 -show_entries stream=codec_name,pix_fmt,nb_read_frames -of default=nw=1 "$output" > stream.txt
    grep -Fx 'codec_name=av1' stream.txt
    grep -Fx "pix_fmt=$fmt" stream.txt
    grep -Fx "nb_read_frames=$frames" stream.txt
    ffmpeg -v error -xerror -i "$output" -f null -
}
verify_log() {
    local log=$1
    grep -F "encsvtav1: Essential v$ESSENTIAL_VERSION" "$log"
    grep -F "SVT-AV1-Essential Encoder Lib v$ESSENTIAL_VERSION" "$log"
    grep -Ei 'asm level selected.*(ss[e0-9]|avx|sse)' "$log"
    if grep -Ei 'error parsing option|Svt\[error\]' "$log"; then exit 1; fi
}
for lang in C.UTF-8 de_DE.UTF-8; do
    for depth in 8 10; do
        input=input.mkv
        if [[ $depth == 10 ]]; then input=input10.mkv; fi
        log="$lang-$depth.log"
        envargs=(LC_ALL="$lang")
        if [[ $lang == de_DE.UTF-8 ]]; then envargs+=(LD_PRELOAD="$tmp/locale-test.so"); fi
        # Apply preload ONLY to the CLI, not to the timeout utility.
        if ! timeout 180 env "${envargs[@]}" "$bin/HandBrakeCLI" "${args[@]}" -i "$input" -e svt_av1_10bit -x "$opts" -o "$lang-$depth.mkv" >"$log" 2>&1; then
            cat "$log"; exit 1
        fi
        verify_log "$log"
        if [[ $lang == de_DE.UTF-8 ]]; then grep -F 'CI numeric locale: ,' "$log"; fi
        verify_video "$lang-$depth.mkv" yuv420p10le 48
    done
done
# The upstream parser is intentionally unchanged. Test a valid fractional
# Essential option under the documented C locale; old fractional QP scale is
# now invalid irrespective of locale.
timeout 180 "$bin/HandBrakeCLI" "${args[@]}" -i input.mkv -e svt_av1_10bit -x "$opts:ac-bias=1.5" -o decimal.mkv >decimal.log 2>&1 || { cat decimal.log; exit 1; }
verify_log decimal.log
verify_video decimal.mkv yuv420p10le 48
for opt in 'qp-scale-compress-strength=1.5' 'spy-rd=1'; do
    status=0
    timeout 60 "$bin/HandBrakeCLI" "${args[@]}" -i input.mkv -e svt_av1_10bit -x "$opt" -o bad.mkv >bad.log 2>&1 || status=$?
    if (( status == 0 || status >= 124 )); then cat bad.log; exit 1; fi
    grep -F "error parsing option ${opt%%=*}" bad.log
    rm -f bad.mkv
done

# Reproduce the geometry, MKV, VFR, SDR and AAC passthrough of the reported job
# using only a synthetic test card and silent audio.
ffmpeg -v error -f lavfi -i 'testsrc2=size=1920x1022:rate=25:duration=4' \
    -f lavfi -i 'anullsrc=r=48000:cl=stereo' -t 4 -c:v ffv1 -c:a aac real-profile.mkv
timeout 240 "$bin/HandBrakeCLI" --no-stdin --min-duration 0 -i real-profile.mkv \
    -e svt_av1_10bit --encoder-preset 4 --encoder-tune vq --encoder-profile main \
    --encoder-level 4.1 -q 30 --vfr --crop-mode none -f av_mkv \
    -a 1 -E copy:aac -x "$opts:asm=avx2" -o real-profile-out.mkv >real-profile.log 2>&1 || { cat real-profile.log; exit 1; }
verify_log real-profile.log
grep -Ei "asm level selected.*avx2" real-profile.log
verify_video real-profile-out.mkv yuv420p10le 100
ffprobe -v error -select_streams a:0 -show_entries stream=codec_name -of default=nw=1 real-profile-out.mkv | grep -Fx codec_name=aac
grep -i 'AAC Passthru' real-profile.log
ffprobe -v error -select_streams v:0 -show_entries stream=width,height -of default=nw=1 real-profile-out.mkv > geometry.txt
grep -Fx width=1920 geometry.txt
grep -Fx height=1022 geometry.txt
