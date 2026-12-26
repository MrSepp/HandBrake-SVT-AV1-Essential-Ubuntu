#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Compare the just-built CLI to a pinned, independently verified reference.

No network, no builds, no publication. All clips are generated losslessly.
These are conservative initial regression tolerances, not absolute quality targets.
"""
import argparse
import json
import math
import os
from pathlib import Path
import re
import shutil
import statistics
import subprocess
import tempfile
import time
import unittest

RF = (26, 30, 34)
# Each metric is evaluated per test clip, not just as an aggregate.
TOLERANCES = {"ssim_mean": 0.010, "ssim_p05": 0.025, "psnr_mean": 1.0}
CLIPS = {
    "motion": ("testsrc2=size=640x360:rate=24:duration=5", ""),
    "texture": ("testsrc2=size=640x360:rate=24:duration=5",
                "noise=alls=14:allf=t+u:all_seed=47"),
    "dark": ("nullsrc=size=640x360:rate=24:duration=5",
             "format=yuv420p10le,geq=lum='64+128*X/W+48*sin((X+N*3)/25)*sin(Y/19)':cb='512+28*sin(Y/17)':cr='512+28*cos(X/21)'"),
}
PRACTICE_RF = (30, 32, 33, 34)
PRACTICE_SIZE = (1920, 1080)
FRAMES = 120
FMT = "yuv420p10le"
FF = ["ffmpeg", "-nostdin", "-hide_banner", "-v", "error", "-xerror", "-threads", "2"]


def require(condition, message):
    if not condition:
        raise RuntimeError(message)


def command(args, *, cwd=None, log=None, timeout=600):
    if log is None:
        return subprocess.check_output(args, cwd=cwd, stderr=subprocess.PIPE,
                                       text=True, timeout=timeout)
    with log.open("w") as out:
        subprocess.run(args, cwd=cwd, stdout=out, stderr=subprocess.STDOUT,
                       check=True, timeout=timeout)
    return log.read_text()


def probe(path, *args):
    return json.loads(command(["ffprobe", "-v", "error", *args, "-of", "json", str(path)]))


def fixture(name, path):
    source, vf = (("testsrc2=size=1920x1080:rate=24:duration=5", "noise=alls=10:allf=t+u:all_seed=47")
                  if name == "practice" else CLIPS[name])
    args = FF + ["-filter_threads", "1", "-f", "lavfi", "-i", source]
    if vf:
        args += ["-vf", vf]
    command(args + ["-frames:v", str(FRAMES), "-an", "-c:v", "ffv1",
                    "-pix_fmt", FMT, "-color_primaries", "bt709",
                    "-color_trc", "bt709", "-colorspace", "bt709", str(path)])


def hashes(path, decoder):
    output = command(FF + ["-c:v", decoder, "-i", str(path), "-map", "0:v:0",
                           "-an", "-pix_fmt", FMT, "-f", "framemd5", "-"])
    result = [line.rsplit(",", 1)[-1].strip()
              for line in output.splitlines() if not line.startswith("#") and line.strip()]
    require(len(result) == FRAMES, f"{path}: {decoder} decoded {len(result)} frames")
    return result


def percentile(values, fraction):
    require(bool(values), "empty metric result")
    return sorted(values)[math.floor((len(values) - 1) * fraction)]


def retain_metric_log(source, destination):
    """Preserve raw frame stats across a Docker bind mount (different st_dev).

    Never rename from /tmp into /diagnostics. The temporary source is removed
    only by TemporaryDirectory cleanup, and a copy error remains fatal.
    """
    require(source.is_file() and source.stat().st_size > 0,
            f"missing or empty frame statistics: {source}")
    shutil.copyfile(source, destination)
    require(source.stat().st_size == destination.stat().st_size,
            f"incomplete frame statistics copy: {destination}")


def metrics(source, encoded, work, name, diagnostics, *, size=(640, 360), xpsnr=False):
    stream = probe(encoded, "-select_streams", "v:0", "-show_streams")["streams"][0]
    require((stream["codec_name"], stream["pix_fmt"], stream["width"], stream["height"])
            == ("av1", FMT, *size), f"unexpected stream: {stream}")
    require(hashes(encoded, "libdav1d") == hashes(encoded, "libaom-av1"),
            f"{name}: independent AV1 decoders disagree")
    packets = probe(encoded, "-select_streams", "v:0", "-show_packets",
                    "-show_entries", "packet=size")["packets"]
    size = sum(int(p["size"]) for p in packets)
    require(size > 0, "missing video packets")
    result = {"bytes": size}
    metric_specs = [("ssim", "All"), ("psnr", "psnr_avg")]
    if xpsnr:
        metric_specs.append(("xpsnr", "XPSNR y"))
    for metric, token in metric_specs:
        stats = work / f"{name}.{metric}"
        # Frame count checked separately; align by index, not muxer rounding.
        graph = ("[0:v]settb=1/24,setpts=N[a];[1:v]settb=1/24,setpts=N[b];"
                 f"[a][b]{metric}=stats_file={stats.name}:shortest=1")
        command(FF + ["-c:v", "libdav1d", "-i", str(encoded), "-i", str(source),
                      "-filter_complex_threads", "1", "-filter_complex", graph,
                      "-an", "-f", "null", "-"], cwd=work)
        retain_metric_log(stats, diagnostics / f"{name}.{metric}.log")
        vals = [float(x) for x in re.findall(rf"\b{re.escape(token)}:\s*([\d.]+|inf)", stats.read_text())]
        require(len(vals) == FRAMES, f"{name}: {metric} only {len(vals)} frames")
        # Identical samples have infinite PSNR; cap at the generous finite 100 dB
        # for stable interpolation/comparison. Retain raw per-frame stats.
        vals = [min(v, 100.0) if metric in ("psnr", "xpsnr") else v for v in vals]
        require(all(math.isfinite(x) for x in vals), f"nonfinite {metric}")
        result[f"{metric}_mean"] = statistics.mean(vals)
        result[f"{metric}_p05"] = percentile(vals, 0.05)
    return result


def at_size(points, size, key):
    """Piecewise interpolation in log payload-size space; never extrapolate."""
    points = sorted(points, key=lambda a: a["bytes"])
    for p in points:
        if p["bytes"] == size:
            return p[key]
    for a, b in zip(points, points[1:]):
        if a["bytes"] < size < b["bytes"]:
            weight = math.log(size / a["bytes"]) / math.log(b["bytes"] / a["bytes"])
            return a[key] + weight * (b[key] - a[key])
    raise RuntimeError(f"reference size {size} not bracketed by candidate: "
                       f"{[p['bytes'] for p in points]}")


def compare(reference, candidate, target_rf=30):
    target = next(p for p in reference if p["rf"] == target_rf)
    diffs = {k: at_size(candidate, target["bytes"], k) - target[k] for k in TOLERANCES}
    failures = [f"{k}: {v:+.6f} (limit -{TOLERANCES[k]})"
                for k, v in diffs.items() if v < -TOLERANCES[k]]
    return diffs, failures


def encode(binary, source, output, rf, lp, log, *, mp4=False):
    opts = f"keyint=250:film-grain=0:lp={lp}"
    args = [str(binary), "--no-stdin", "--min-duration", "0", "-i", str(source),
            "--crop-mode", "none", "-a", "none", "-e", "svt_av1_10bit",
            "--encoder-preset", "4", "--encoder-tune", "vq", "-q", str(rf),
            "--cfr", "-r", "24", "-x", opts, "-f", "av_mp4" if mp4 else "av_mkv",
            "-o", str(output)]
    start = time.monotonic()
    # GNU time collects per-process peak RSS and CPU time (not hardware power).
    timings = log.with_suffix(".time.log")
    data = command(["/usr/bin/time", "-f", "%e %U %S %M", "-o", str(timings)]
                   + args, log=log)
    require(not re.search(r"error parsing option|Svt\[error\]|encode failed", data, re.I),
            f"encoder error in {log}")
    require("SVT-AV1-Essential Encoder Lib v" in data,
            f"encoder version missing: {log}")
    require(bool(re.search(r"Level of Parallelism:\s*\d+", data)), f"missing LP: {log}")
    wall, user, system, rss = map(float, timings.read_text().split())
    return {"wall_seconds": wall, "cpu_seconds": user + system,
            "peak_rss_kib": int(rss), "elapsed_seconds": time.monotonic() - start}


def run(candidate, reference, practice_reference, diagnostics):
    diagnostics.mkdir(parents=True, exist_ok=True)
    report = {"tolerances": TOLERANCES, "clips": {}, "parallelism": [], "failures": []}
    report_file = diagnostics / "quality-report.json"
    try:
        with tempfile.TemporaryDirectory(prefix="hb-quality-") as tmp:
            work = Path(tmp)
            for name in CLIPS:
                source = work / f"{name}.mkv"
                fixture(name, source)
                results = {"reference": [], "candidate": []}
                report["clips"][name] = results
                # Alternate execution order to limit warm-cache bias.
                for rf in RF:
                    pairs = [("reference", reference), ("candidate", candidate)]
                    if rf == 30:
                        pairs.reverse()
                    for role, binary in pairs:
                        label = f"{name}-{role}-{rf}"
                        output = work / f"{label}.mkv"
                        timing = encode(binary, source, output, rf, 0,
                                        diagnostics / f"{label}.log")
                        entry = {"rf": rf, **timing, **metrics(source, output, work, label, diagnostics)}
                        results[role].append(entry)
                        output.unlink()
                try:
                    diffs, bad = compare(results["reference"], results["candidate"])
                    results["matched_reference_rf30_delta"] = diffs
                    report["failures"].extend(f"{name}: {x}" for x in bad)
                except RuntimeError as err:
                    report["failures"].append(f"{name}: {err}")
                source.unlink()
            # Actual user profile: 1080p SDR, Preset 4, VQ, RF 32, LP 6.
            # Keep Build 7.1 for the original regression matrix and compare the
            # new 1080p profile against separately pinned current Build 7.3.
            source = work / "practice.mkv"
            fixture("practice", source)
            result = {"reference": [], "candidate": []}
            report["practice_1080p_rf32_lp6"] = result
            for rf in PRACTICE_RF:
                pairs = [("reference", practice_reference), ("candidate", candidate)]
                if rf % 2 == 0:
                    pairs.reverse()
                for role, binary in pairs:
                    label = f"practice-{role}-rf{rf}-lp6"
                    output = work / f"{label}.mkv"
                    log = diagnostics / f"{label}.log"
                    timing = encode(binary, source, output, rf, 6, log)
                    require(re.search(r"Level of Parallelism:\s*6\b", log.read_text()), f"{label}: LP 6 not selected")
                    result[role].append({"rf": rf, **timing, **metrics(source, output, work, label, diagnostics, size=PRACTICE_SIZE, xpsnr=True)})
                    output.unlink()
            try:
                diffs, bad = compare(result["reference"], result["candidate"], 32)
                reference32 = next(p for p in result["reference"] if p["rf"] == 32)
                candidate32 = next(p for p in result["candidate"] if p["rf"] == 32)
                # XPSNR is diagnostic until its variation and tolerances have
                # been calibrated. Existing SSIM/PSNR gates remain unchanged.
                diffs["xpsnr_mean"] = at_size(result["candidate"], reference32["bytes"], "xpsnr_mean") - reference32["xpsnr_mean"]
                result["matched_reference_rf32_delta"] = diffs
                result["rf32_payload_ratio"] = candidate32["bytes"] / reference32["bytes"]
                report["failures"].extend(f"practice: {x}" for x in bad)
            except RuntimeError as err:
                report["failures"].append(f"practice: {err}")
            source.unlink()
            source = work / "lp.mkv"
            fixture("motion", source)
            # Exercise MP4 and two explicit parallelism extremes without assuming
            # equal encoded bytes between different threading configurations.
            for lp in (1, 6):
                label = f"parallel-lp{lp}"
                output = work / f"{label}.mp4"
                rec = encode(candidate, source, output, 30, lp,
                             diagnostics / f"{label}.log", mp4=True)
                log = (diagnostics / f"{label}.log").read_text()
                require(re.search(rf"Level of Parallelism:\s*{lp}\b", log),
                        f"LP {lp} not selected")
                rec.update(metrics(source, output, work, label, diagnostics))
                report["parallelism"].append({"lp": lp, **rec})
                output.unlink()
        require(not report["failures"], "; ".join(report["failures"]))
    except Exception as err:
        report["failures"].append(str(err))
        raise
    finally:
        report_file.write_text(json.dumps(report, indent=2, allow_nan=False) + "\n")
        print(report_file.read_text())


class MathTests(unittest.TestCase):
    def test_metric_log_copy(self):
        with tempfile.TemporaryDirectory() as tmp:
            src = Path(tmp) / "motion.ssim"
            dst = Path(tmp) / "motion.ssim.log"
            src.write_bytes(b"n:1 All:0.99\n")
            retain_metric_log(src, dst)
            self.assertEqual(src.read_bytes(), dst.read_bytes())
            with self.assertRaises(RuntimeError):
                retain_metric_log(src.with_name("missing.ssim"), dst)

    def test_cross_device_metric_log_copy(self):
        # Linux /dev/shm is typically tmpfs, /tmp is the container filesystem.
        # Check the device numbers instead of assuming they differ.
        if not Path("/dev/shm").is_dir():
            self.skipTest("no /dev/shm")
        with tempfile.TemporaryDirectory() as a, tempfile.TemporaryDirectory(dir="/dev/shm") as b:
            src, dst = Path(a) / "frames.psnr", Path(b) / "frames.psnr.log"
            if Path(a).stat().st_dev == Path(b).stat().st_dev:
                self.skipTest("no distinct filesystems in this environment")
            src.write_bytes(b"n:1 psnr_avg:42.0\n")
            # Demonstrate the actual old failure mode, then exercise the fix.
            with self.assertRaises(OSError) as exc:
                src.rename(dst)
            import errno
            self.assertEqual(exc.exception.errno, errno.EXDEV)
            retain_metric_log(src, dst)
            self.assertEqual(src.read_bytes(), dst.read_bytes())

    def test_practice_target(self):
        base = {"ssim_mean": .97, "ssim_p05": .92, "psnr_mean": 40.0}
        p = [{"rf": 30, "bytes": 120, **base}, {"rf": 32, "bytes": 100, **base}, {"rf": 34, "bytes": 80, **base}]
        d, bad = compare(p, p, 32)
        self.assertEqual(d, {k: 0.0 for k in TOLERANCES})
        self.assertFalse(bad)

    def test_interpolation(self):
        points = [{"bytes": 100, "q": 1.0}, {"bytes": 400, "q": 3.0}]
        self.assertAlmostEqual(at_size(points, 200, "q"), 2.0)
        self.assertEqual(at_size(points, 100, "q"), 1.0)
        with self.assertRaises(RuntimeError):
            at_size(points, 500, "q")

    def test_gate(self):
        v = {"rf": 30, "bytes": 200, "ssim_mean": .95, "ssim_p05": .90,
             "psnr_mean": 40.0}
        self.assertEqual(compare([v], [v])[1], [])
        bad = dict(v, ssim_p05=.80)
        self.assertTrue(compare([v], [bad])[1])


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--self-test", action="store_true")
    parser.add_argument("--candidate", type=Path)
    parser.add_argument("--reference", type=Path)
    parser.add_argument("--practice-reference", type=Path)
    parser.add_argument("--diagnostics", type=Path)
    args = parser.parse_args()
    if args.self_test:
        suite = unittest.defaultTestLoader.loadTestsFromTestCase(MathTests)
        raise SystemExit(not unittest.TextTestRunner(verbosity=2).run(suite).wasSuccessful())
    require(all((args.candidate, args.reference, args.practice_reference, args.diagnostics)), "missing paths")
    os.environ["LC_ALL"] = "C.UTF-8"
    os.environ.pop("SVT_LOG_FILE", None)
    os.environ["SVT_LOG"] = "4"
    run(args.candidate.resolve(), args.reference.resolve(), args.practice_reference.resolve(), args.diagnostics.resolve())
