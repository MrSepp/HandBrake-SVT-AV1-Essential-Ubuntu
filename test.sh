#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
set -Eeuo pipefail
trap 'status=$?; echo "Validation failed at line $LINENO, exit $status: $BASH_COMMAND" >&2' ERR
here=$(cd -- "$(dirname -- "$0")" && pwd)
# shellcheck source=versions.env
source "$here/versions.env"
bin=$(realpath "${1:?expected a directory with ghb and HandBrakeCLI}")
tmp=$(mktemp -d)
cleanup() {
    local status=$?
    if [[ -n ${TEST_LOG_DIR:-} ]]; then
        mkdir -p "$TEST_LOG_DIR"
        find "$tmp" -maxdepth 1 -type f \( -name '*.log' -o -name '*.deps' \) \
            -exec cp -- {} "$TEST_LOG_DIR/" \; || true
    fi
    rm -rf -- "$tmp"
    return "$status"
}
trap cleanup EXIT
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
    readelf -W -d "$bin/$app" > "$app.dynamic.log"
    readelf -W --version-info "$bin/$app" > "$app.versions.log"
    readelf -W -n "$bin/$app" > "$app.notes.log"
    cat "$app.dynamic.log" "$app.versions.log" "$app.notes.log"
    if grep -E '\((RPATH|RUNPATH)\)' "$app.dynamic.log" ||
       grep -E 'x86 ISA needed:.*x86-64-v4' "$app.notes.log"; then exit 1; fi
    max_glibc=$(grep -oE 'GLIBC_[0-9]+(\.[0-9]+)+' "$app.versions.log" | sed 's/GLIBC_//' | sort -Vu | tail -1)
    [[ -n $max_glibc && $(printf '%s\n' 2.43 "$max_glibc" | sort -V | tail -1) == 2.43 ]]
    ldd -r "$bin/$app" > "$app.relocations.log"
    if grep -Ei 'not found|undefined symbol' "$app.relocations.log"; then exit 1; fi
    if grep -Ei 'not found|libSvtAv1Enc' "$app.deps"; then exit 1; fi
done
timeout 30 xvfb-run -a "$bin/ghb" --help > ghb-help
grep -F -- '--preset' ghb-help
# Opening a real GTK window checks resources and display initialization.
# End the process after observing the window, not simply after --help.
# shellcheck disable=SC2016
GDK_BACKEND=x11 GSK_RENDERER=cairo timeout 40 xvfb-run -a dbus-run-session -- bash -c '
    "$1" &
    child=$!
    trap "kill \$child 2>/dev/null || true; wait \$child 2>/dev/null || true" EXIT
    for _ in $(seq 1 25); do
        kill -0 "$child" || exit 1
        xwininfo -root -tree > windows.log
        if grep -qi "HandBrake" windows.log; then exit 0; fi
        sleep 1
    done
    exit 1
' _ "$bin/ghb" > ghb-window.log 2>&1 || { cat ghb-window.log; cat windows.log 2>/dev/null || true; exit 1; }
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
verify_bias() {
    local log=$1 expected=$2
    grep -E "sharpness / luminance-based QP bias[[:space:]]*:[[:space:]]*-?[0-9]+[[:space:]]*/[[:space:]]*$expected([[:space:]]|$)" "$log"
}
run_encode() {
    local log=$1 seconds=$2 status=0
    shift 2
    timeout "$seconds" "$@" >"$log" 2>&1 || status=$?
    if (( status != 0 )); then
        cat "$log"
        echo "Encoder process exit status: $status"
        if (( status >= 128 && status <= 192 )) && command -v gdb >/dev/null; then
            # Re-run only the crashing command, never recompile. Keep original
            # failure status even if address randomization prevents reproduction.
            timeout 180 gdb --batch --return-child-result \
                -ex 'set pagination off' -ex 'set debuginfod enabled off' \
                -ex 'set disable-randomization off' -ex run -ex 'thread apply all bt' \
                --args "$@" >"$log.backtrace.log" 2>&1 || true
            cat "$log.backtrace.log"
        fi
        return "$status"
    fi
}
for lang in C.UTF-8 de_DE.UTF-8; do
    for depth in 8 10; do
        for simd in auto avx2; do
            input=input.mkv
            if [[ $depth == 10 ]]; then input=input10.mkv; fi
            name="$lang-$depth-$simd"
            envargs=(LC_ALL="$lang")
            if [[ $lang == de_DE.UTF-8 ]]; then envargs+=(LD_PRELOAD="$tmp/locale-test.so"); fi
            simdopts=$opts
            if [[ $simd == avx2 ]]; then simdopts="$opts:asm=avx2"; fi
            run_encode "$name.log" 180 /usr/bin/env "${envargs[@]}" "$bin/HandBrakeCLI" \
                "${args[@]}" -i "$input" -e svt_av1_10bit -x "$simdopts" -o "$name.mkv"
            verify_log "$name.log"
            verify_bias "$name.log" 10
            if [[ $lang == de_DE.UTF-8 ]]; then grep -F 'CI numeric locale: ,' "$name.log"; fi
            if [[ $simd == avx2 ]]; then grep -Ei 'asm level selected.*avx2' "$name.log"; fi
            verify_video "$name.mkv" yuv420p10le 48
        done
    done
done
# HandBrake scopes SVT numeric parameter parsing to a C numeric locale.
# Test fractional values in both locales, not just integer-only parameters.
for lang in C.UTF-8 de_DE.UTF-8; do
    envargs=(LC_ALL="$lang")
    if [[ $lang == de_DE.UTF-8 ]]; then envargs+=(LD_PRELOAD="$tmp/locale-test.so"); fi
    run_encode "decimal-$lang.log" 180 /usr/bin/env "${envargs[@]}" "$bin/HandBrakeCLI"         "${args[@]}" -i input.mkv -e svt_av1_10bit -x "$opts:ac-bias=1.5" -o "decimal-$lang.mkv"
    verify_log "decimal-$lang.log"
    verify_video "decimal-$lang.mkv" yuv420p10le 48
done
for opt in 'qp-scale-compress-strength=1.5' 'spy-rd=1' 'hbd-mds=1'; do
    status=0
    timeout 60 "$bin/HandBrakeCLI" "${args[@]}" -i input.mkv -e svt_av1_10bit -x "$opt" -o bad.mkv > "bad-${opt%%=*}.log" 2>&1 || status=$?
    if (( status == 0 || status >= 124 )); then cat "bad-${opt%%=*}.log"; exit 1; fi
    grep -F "error parsing option ${opt%%=*}" "bad-${opt%%=*}.log"
    rm -f bad.mkv
done

# Film grain synthesis and HDR10 signalling are independent short tests.
run_encode grain.log 180 "$bin/HandBrakeCLI" "${args[@]}" -i input10.mkv -e svt_av1_10bit \
    -x 'keyint=250:film-grain=8:film-grain-denoise=0' -o grain.mkv
verify_log grain.log
verify_video grain.mkv yuv420p10le 48
# Exercise the candidate's own AV1 decoder with grain-bearing AV1 input.
run_encode av1-input.log 180 "$bin/HandBrakeCLI" "${args[@]}" -i grain.mkv -e svt_av1_10bit -x "$opts" -o av1-input-transcoded.mkv
verify_log av1-input.log
verify_video av1-input-transcoded.mkv yuv420p10le 48
ffmpeg -v info -i grain.mkv -map 0:v:0 -c copy -bsf:v trace_headers -f null - 2> grain-headers.log
grep -E 'film_grain_params_present.*= 1' grain-headers.log >/dev/null
grep -E 'apply_grain.*= 1' grain-headers.log >/dev/null

ffmpeg -v error -f lavfi -i 'testsrc2=size=480x272:rate=24:duration=2' \
    -pix_fmt yuv420p10le -color_primaries bt2020 -color_trc smpte2084 -colorspace bt2020nc \
    -c:v libx265 -preset ultrafast \
    -x265-params 'pools=1:frame-threads=1:repeat-headers=1:hdr10=1:colorprim=bt2020:transfer=smpte2084:colormatrix=bt2020nc:master-display=G(13250,34500)B(7500,3000)R(34000,16000)WP(15635,16450)L(10000000,50):max-cll=1000,400' hdr.mkv 2> hdr-source.log
ffprobe -v error -select_streams v:0 -show_entries stream=color_space,color_transfer,color_primaries -of default=nw=1 hdr.mkv > hdr-source-colors.log
grep -Fx color_space=bt2020nc hdr-source-colors.log
grep -Fx color_transfer=smpte2084 hdr-source-colors.log
grep -Fx color_primaries=bt2020 hdr-source-colors.log
# In MKV, the source may carry only some CICP fields in the track header;
# the HEVC bitstream supplies the rest. Verify the input and output metadata
# in decoded frames, in addition to the container-level color tags.
for lang in C.UTF-8 de_DE.UTF-8; do
    envargs=(LC_ALL="$lang")
    if [[ $lang == de_DE.UTF-8 ]]; then envargs+=(LD_PRELOAD="$tmp/locale-test.so"); fi
    name="hdr-$lang"
    run_encode "$name.log" 180 /usr/bin/env "${envargs[@]}" "$bin/HandBrakeCLI"         "${args[@]}" -i hdr.mkv -e svt_av1_10bit -x "$opts" -o "$name.mkv"
    verify_log "$name.log"
    grep -F 'color profile: 9-16-9' "$name.log"
    verify_bias "$name.log" 0
    verify_video "$name.mkv" yuv420p10le 48
    ffprobe -v error -select_streams v:0 -show_entries stream=color_space,color_transfer,color_primaries -of default=nw=1 "$name.mkv" > "$name-colors.log"
    cat "$name-colors.log"
    grep -Fx color_space=bt2020nc "$name-colors.log"
    grep -Fx color_transfer=smpte2084 "$name-colors.log"
    grep -Fx color_primaries=bt2020 "$name-colors.log"
done
python3 - <<'HDRTEST'
import json
import subprocess
from fractions import Fraction
def frames(file):
    return json.loads(subprocess.check_output([
        "ffprobe", "-v", "error", "-select_streams", "v:0", "-show_frames",
        "-show_entries", "frame=color_space,color_transfer,color_primaries:frame_side_data",
        "-of", "json", file
    ]))["frames"]
def metadata(file):
    result = {}
    fs = frames(file)
    with open(file + "-frames.log", "w") as log:
        json.dump(fs, log, indent=2)
    assert len(fs) == 48, (file, len(fs))
    for f in fs:
        assert (f.get("color_space"), f.get("color_transfer"), f.get("color_primaries")) == (
            "bt2020nc", "smpte2084", "bt2020"), (file, f)
        for sd in f.get("side_data_list", []):
            if sd["side_data_type"] in ("Mastering display metadata", "Content light level metadata"):
                result[sd["side_data_type"]] = sd
    assert set(result) == {"Mastering display metadata", "Content light level metadata"}, (file, result)
    return result
src = metadata("hdr.mkv")
for file in ("hdr-C.UTF-8.mkv", "hdr-de_DE.UTF-8.mkv"):
    dst = metadata(file)
    for k in ("max_content", "max_average"):
        assert dst["Content light level metadata"][k] == src["Content light level metadata"][k], (file, k)
    # HEVC and AV1 use different fixed-point scales.
    for k in ("red_x", "red_y", "green_x", "green_y", "blue_x", "blue_y",
              "white_point_x", "white_point_y", "min_luminance", "max_luminance"):
        a = float(Fraction(src["Mastering display metadata"][k]))
        b = float(Fraction(dst["Mastering display metadata"][k]))
        tolerance = 0.00015 if k != "max_luminance" else 0.01
        assert abs(a-b) <= tolerance, (file, k, a, b)
    print(file, "HDR10 color and static metadata verified")
HDRTEST

# Explicit HDR bias remains available and is not silently overridden.
run_encode hdr-bias-override.log 180 "$bin/HandBrakeCLI" "${args[@]}" -i hdr.mkv -e svt_av1_10bit -x "$opts:luminance-qp-bias=5" -o hdr-bias-override.mkv
verify_log hdr-bias-override.log
verify_bias hdr-bias-override.log 5
verify_video hdr-bias-override.mkv yuv420p10le 48

# Actual variable frame durations (40 and 80 ms), not just VFR mode on CFR footage.
ffmpeg -v error -f lavfi -i 'testsrc2=size=1920x1022:rate=25:duration=4' \
    -f lavfi -i 'sine=frequency=997:sample_rate=48000:duration=5.96' \
    -vf 'setpts=N+floor(N/2)' -fps_mode vfr -c:v ffv1 -c:a aac real-profile.mkv
run_encode real-profile.log 420 "$bin/HandBrakeCLI" --no-stdin --min-duration 0 -i real-profile.mkv \
    -e svt_av1_10bit --encoder-preset 4 --encoder-tune vq --encoder-profile main \
    --encoder-level 4.1 -q 30 --vfr --crop-mode none -f av_mkv \
    -a 1 -E copy:aac -x "$opts:asm=avx2" -o real-profile-out.mkv
verify_log real-profile.log
grep -Ei "asm level selected.*avx2" real-profile.log
verify_video real-profile-out.mkv yuv420p10le 100
ffprobe -v error -select_streams a:0 -show_entries stream=codec_name -of default=nw=1 real-profile-out.mkv | grep -Fx codec_name=aac
grep -i 'AAC Passthru' real-profile.log
ffprobe -v error -select_streams v:0 -show_entries stream=width,height -of default=nw=1 real-profile-out.mkv > geometry.log
grep -Fx width=1920 geometry.log
grep -Fx height=1022 geometry.log
python3 - <<'PYTEST'
import json
import subprocess

def probe(file, stream, *args):
    return json.loads(subprocess.check_output(
        ["ffprobe", "-v", "error", "-select_streams", stream, *args, "-of", "json", file]))

src, dst = "real-profile.mkv", "real-profile-out.mkv"
def pts(file):
    frames = probe(file, "v:0", "-show_frames", "-show_entries", "frame=best_effort_timestamp_time")
    return [round(float(f["best_effort_timestamp_time"]) * 1000) for f in frames["frames"]]
a, b = pts(src), pts(dst)
assert len(a) == len(b) == 100
durations = set(y-x for x,y in zip(a,a[1:]))
assert len(durations) > 1, durations
# MKV rounds timestamps to milliseconds. Allow a 2 ms muxing tolerance.
assert all(abs((x-a[0])-(y-b[0])) <= 2 for x,y in zip(a,b)), "VFR timestamps changed"
def audio_hashes(file):
    packets = probe(file, "a:0", "-show_packets", "-show_data_hash", "sha256", "-show_entries", "packet=data_hash")
    return [p["data_hash"] for p in packets["packets"]]
a, b = audio_hashes(src), audio_hashes(dst)
# Start/end packet clipping is permitted; payloads of retained packets must
# match in order. At most four AAC packets may be dropped at the boundaries.
assert len(b) >= len(a)-4 and len(b) <= len(a)
assert any(a[i:i+len(b)] == b for i in range(len(a)-len(b)+1)), "AAC payload changed"
print("VFR timestamp and AAC packet payload checks passed")
PYTEST

# HLG must remain HLG; preserve video bitstream and container color tags.
ffmpeg -v error -f lavfi -i 'testsrc2=size=480x272:rate=24:duration=2' \
    -pix_fmt yuv420p10le -color_primaries bt2020 -color_trc arib-std-b67 -colorspace bt2020nc \
    -c:v libx265 -preset ultrafast \
    -x265-params 'pools=1:frame-threads=1:repeat-headers=1:colorprim=bt2020:transfer=arib-std-b67:colormatrix=bt2020nc' hlg.mkv 2> hlg-source.log
run_encode hlg.log 180 "$bin/HandBrakeCLI" "${args[@]}" -i hlg.mkv -e svt_av1_10bit -x "$opts" -o hlg-out.mkv
verify_log hlg.log
verify_bias hlg.log 0
verify_video hlg-out.mkv yuv420p10le 48
python3 - <<'HLGTEST'
import json
import subprocess
for path in ("hlg.mkv", "hlg-out.mkv"):
    data = json.loads(subprocess.check_output([
        "ffprobe", "-v", "error", "-select_streams", "v:0", "-show_frames", "-show_streams",
        "-show_entries", "stream=color_space,color_transfer,color_primaries:frame=color_space,color_transfer,color_primaries",
        "-of", "json", path]))
    assert len(data["frames"]) == 48
    for item in data["streams"] + data["frames"]:
        assert (item.get("color_space"), item.get("color_transfer"), item.get("color_primaries")) == (
            "bt2020nc", "arib-std-b67", "bt2020"), (path, item)
    print(path, "HLG tags verified")
HLGTEST

# Multiple audio tracks and a text subtitle in MKV; verify actual payloads.
cat > subtitle.srt <<'SRT'
1
00:00:00,250 --> 00:00:01,250
Quality gate subtitle.
SRT
ffmpeg -v error -f lavfi -i 'testsrc2=size=480x272:rate=24:duration=2' \
    -f lavfi -i 'sine=frequency=440:sample_rate=48000:duration=2' \
    -f lavfi -i 'sine=frequency=880:sample_rate=48000:duration=2' -i subtitle.srt \
    -map 0:v -map 1:a -map 2:a -map 3:s -c:v ffv1 -c:a aac -c:s srt multi.mkv
run_encode multi.log 180 "$bin/HandBrakeCLI" --no-stdin --min-duration 0 --crop-mode none \
    --encoder-preset 4 --encoder-tune vq -q 30 --cfr -r 24 -i multi.mkv -e svt_av1_10bit \
    -x "$opts" -f av_mkv -a 1,2 -E copy:aac,copy:aac -s 1 --subtitle-default=1 -o multi-out.mkv
verify_log multi.log
verify_video multi-out.mkv yuv420p10le 48
python3 - <<'MULTITEST'
import json
import subprocess
def probe(path, *args):
    return json.loads(subprocess.check_output(["ffprobe", "-v", "error", *args, "-of", "json", path]))
src, dst = "multi.mkv", "multi-out.mkv"
streams = probe(dst, "-show_streams")["streams"]
assert [s["codec_name"] for s in streams if s["codec_type"] == "audio"] == ["aac", "aac"]
subs = [s for s in streams if s["codec_type"] == "subtitle"]
assert len(subs) == 1 and subs[0]["codec_name"] == "subrip" and subs[0]["disposition"]["default"] == 1, subs
for track in ("a:0", "a:1"):
    def hashes(path):
        return [p["data_hash"] for p in probe(path, "-select_streams", track,
            "-show_packets", "-show_data_hash", "sha256", "-show_entries", "packet=data_hash")["packets"]]
    a, b = hashes(src), hashes(dst)
    assert len(a)-4 <= len(b) <= len(a) and b, (track, len(a), len(b))
    assert any(a[i:i+len(b)] == b for i in range(len(a)-len(b)+1)), track
srt = subprocess.check_output(["ffmpeg", "-v", "error", "-i", dst, "-map", "0:s:0", "-f", "srt", "-"], text=True)
assert "Quality gate subtitle." in srt, srt
print("Multi-audio payload and subtitle verification passed")
MULTITEST

# Longer source through the actual 10-bit CPU pipeline (not a full-film soak).
ffmpeg -v error -f lavfi -i 'testsrc2=size=1280x720:rate=24:duration=20' \
    -c:v ffv1 -pix_fmt yuv420p10le sustained.mkv
run_encode sustained.log 900 "$bin/HandBrakeCLI" "${args[@]}" -i sustained.mkv -e svt_av1_10bit -x "$opts:lp=0" -o sustained-out.mkv
verify_log sustained.log
verify_video sustained-out.mkv yuv420p10le 480
# Malformed input must not cause a hang, signal crash or output file.
printf 'not a media container\n' > malformed.mkv
status=0
timeout 30 "$bin/HandBrakeCLI" "${args[@]}" -i malformed.mkv -e svt_av1_10bit -x "$opts" \
    -o malformed-out.mkv > malformed.log 2>&1 || status=$?
if (( status >= 124 )) || [[ -s malformed-out.mkv ]]; then
    cat malformed.log
    exit 1
fi
