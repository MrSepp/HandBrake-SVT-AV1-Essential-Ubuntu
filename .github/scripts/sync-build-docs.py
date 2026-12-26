#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Record completed workflow attempts from GitHub metadata, never execute build artifacts."""
import argparse
import json
import os
from pathlib import Path
import re
import subprocess
import unittest

REPO = "MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu"
REPO_ID = 1510589481
# The old release notes and CI links predate the rename.
LEGACY_REPO = "MrSepp/HandBrake-PSYEX-Ubuntu"
WORKFLOW_ID = 467290551
HISTORY = Path("docs/build-history.json")
RECOVERIES = Path("docs/release-recoveries.json")
MIGRATIONS = Path("docs/history-migrations.json")
BASE = f"https://github.com/{REPO}"
TAG_RE = re.compile(r"v[0-9]+\.[0-9]+\.[0-9]+-essential[0-9]+\.[0-9]+\.[0-9]+(?:-[A-Za-z0-9]+)?-build\.[1-9][0-9]*\.(?:0|[1-9][0-9]*)")
# Additional source-only asset, verified independently of the executable files.
SOURCE_ASSET = {
    "tag": "v1.12.0-essential4.3.1-fast-build.7.3",
    "name": "corresponding-source-handbrake-1.12.0-builds-2.1-4.1-7.1-7.3.tar.gz",
    "size": 89448938,
    "digest": "sha256:c66b8f7665a4bdb727017b6ebe221824faac3c4588d8ed347c0178707d680fec",
}
CONCLUSIONS = {"success", "failure", "cancelled", "skipped", "timed_out", "action_required",
               "neutral", "stale", "startup_failure"}
LABEL = {"success": "bestanden", "failure": "fehlgeschlagen", "cancelled": "abgebrochen",
         "skipped": "übersprungen", "timed_out": "Zeitlimit", "action_required": "Eingriff nötig",
         "neutral": "neutral", "stale": "veraltet", "startup_failure": "Startfehler", None: "nicht ausgeführt"}


def require(condition, message):
    if not condition:
        raise ValueError(message)


def api(endpoint, paginate=False):
    command = ["gh", "api"]
    if paginate:
        command += ["--paginate", "--slurp"]
    data = json.loads(subprocess.check_output(command + [f"repos/{REPO}/{endpoint}"], text=True))
    return data


def run_id_link(record):
    return f"{BASE}/actions/runs/{record['run_id']}/attempts/{record['attempt']}"


def tag_link(tag):
    return f"[{tag}]({BASE}/releases/tag/{tag})"


def run_url_pattern(run_id):
    # Accept both repository paths, but never a prefix of another run ID.
    bases = (BASE, f"https://github.com/{LEGACY_REPO}")
    return "(?:" + "|".join(re.escape(f"{base}/actions/runs/{run_id}") for base in bases) + ")"


def clean_text(value):
    # Plain single-line Markdown text from metadata, not trusted as markup.
    safe = re.sub(r"[\r\n\t]+", " ", str(value))[:240]
    return re.sub(r"([\\`*_|<>\[\]])", r"\\\1", safe)


def valid_run(run):
    require(run.get("workflow_id") == WORKFLOW_ID, "wrong workflow")
    require(run.get("head_branch") == "main", "not a main build")
    head_repo = run.get("head_repository") or {}
    require(head_repo.get("id") == REPO_ID and head_repo.get("full_name") in (REPO, LEGACY_REPO),
            "foreign repository")
    require(run.get("status") == "completed", "build not yet completed")
    require(run.get("conclusion") in CONCLUSIONS, "unknown conclusion")
    require(re.fullmatch(r"[a-f0-9]{40}", run.get("head_sha", "")), "invalid commit SHA")


def program_assets(release):
    """Return the three exact binary-release assets; reject unverified extras."""
    tag = release.get("tag_name", "")
    expected = {f"ghb-{tag[1:]}-ubuntu26.04-amd64", f"HandBrakeCLI-{tag[1:]}-ubuntu26.04-amd64", "sha256.txt"}
    assets = release.get("assets", [])
    programs = [a for a in assets if a.get("name") in expected]
    extras = [a for a in assets if a.get("name") not in expected]
    if len(programs) != 3 or {a["name"] for a in programs} != expected:
        return None
    if not TAG_RE.fullmatch(tag):
        return None
    major = int(tag.rsplit('-build.', 1)[1].split('.')[0])
    if major >= 8:
        if len(extras) != 1:
            return None
        extra = extras[0]
        checksum = extra.get('digest') or ''
        if not (extra.get('name') == f'corresponding-source-{tag[1:]}.tar.gz'
                and isinstance(extra.get('size'), int) and extra['size'] > 0
                and re.fullmatch(r'sha256:[a-f0-9]{64}', checksum)
                and checksum[7:] in (release.get('body') or '')):
            return None
    elif extras and not (len(extras) == 1 and tag == SOURCE_ASSET['tag']
                         and all(extras[0].get(k) == SOURCE_ASSET[k] for k in ('name', 'size', 'digest'))):
        return None
    return programs


def release_matches(release, run, migrations=None):
    tag = release.get("tag_name", "")
    if not TAG_RE.fullmatch(tag) or release.get("draft") or release.get("prerelease"):
        return False
    target = release.get("resolved_tag_sha")
    if target != run["head_sha"]:
        migration = (migrations or {}).get("tags", {}).get(tag, {})
        if (migration.get("original_ci_sha") != run["head_sha"] or
                migration.get("new_tag_sha") != target or
                not re.fullmatch(r"[a-f0-9]{40}", target or "")):
            return False
    body = release.get("body") or ""
    run_url = run_url_pattern(run["id"])
    if re.search(rf"{run_url}/attempts/{run['run_attempt']}(?![0-9A-Za-z_/])", body):
        pass
    elif re.search(rf"{run_url}(?![0-9A-Za-z_/])", body):
        # Older notes link only the run. Assign them to the attempt whose
        # execution interval contains publication, not every re-run.
        published = release.get("published_at")
        if not (published and run.get("run_started_at", "") <= published <= run["updated_at"]):
            return False
    else:
        return False
    return program_assets(release) is not None


def verified_manual_recovery(run, states, release, recoveries):
    """Match independently recorded, byte-verified recovery evidence to the release."""
    if not release or states.get("build") != "success" or states.get("validate") != "success":
        return False
    if states.get("publish") != "failure":
        return False
    for recovery in recoveries:
        if (recovery.get("run_id"), recovery.get("attempt"), recovery.get("head_sha"),
                recovery.get("release_tag")) != (run["id"], run["run_attempt"], run["head_sha"], release["tag_name"]):
            continue
        if not (isinstance(recovery.get("artifact_id"), int) and recovery["artifact_id"] > 0
                and re.fullmatch(r"sha256:[a-f0-9]{64}", recovery.get("artifact_digest", ""))):
            continue
        expected = recovery.get("assets", {})
        programs = program_assets(release)
        if programs is None:
            continue
        actual = {a["name"]: a.get("digest") for a in programs}
        if (len(expected) == len(actual) == 3 and expected == actual
                and all(isinstance(digest, str) and re.fullmatch(r"sha256:[a-f0-9]{64}", digest)
                        for digest in actual.values())):
            return True
    return False


def make_record(run, jobs, releases, recoveries=(), migrations=None):
    valid_run(run)
    states = {}
    failed_steps = []
    for job in jobs:
        name = job.get("name")
        if name not in ("build", "validate", "publish"):
            continue
        conclusion = job.get("conclusion")
        require(conclusion is None or conclusion in CONCLUSIONS, "unknown job result")
        states[name] = conclusion
        failed_steps.extend(f"{name}: {step.get('name', '?')}" for step in job.get("steps", [])
                            if step.get("conclusion") in ("failure", "timed_out"))
    matched = [r for r in releases if release_matches(r, run, migrations)]
    require(len(matched) <= 1, "more than one release claims this run")
    published = matched[0]["tag_name"] if matched else None
    verified = bool(published and run["conclusion"] == "success"
                    and all(states.get(k) == "success" for k in ("build", "validate", "publish")))
    record = {
        "run_id": int(run["id"]), "run_number": int(run["run_number"]),
        "attempt": int(run["run_attempt"]), "head_sha": run["head_sha"],
        "completed_at": run["updated_at"], "conclusion": run["conclusion"],
        "jobs": states, "failed_steps": failed_steps,
        "release_tag": published, "release_verified": verified,
    }
    if matched and matched[0]["resolved_tag_sha"] != run["head_sha"]:
        record["release_tag_sha"] = matched[0]["resolved_tag_sha"]
    if verified_manual_recovery(run, states, matched[0] if matched else None, recoveries):
        record["manual_recovery_verified"] = True
    return record


def managed(path, marker, content):
    start, end = f"<!-- {marker}:start -->", f"<!-- {marker}:end -->"
    source = path.read_text()
    require(source.count(start) == source.count(end) == 1, f"invalid markers in {path}")
    before, remainder = source.split(start, 1)
    _, after = remainder.split(end, 1)
    path.write_text(f"{before}{start}\n{content.rstrip()}\n{end}{after}")


def release_cell(record):
    tag = record["release_tag"]
    if not tag:
        return "Kein zugeordneter Release"
    if record.get("manual_recovery_verified"):
        return tag_link(tag) + " (manuell veröffentlicht; SHA-256 verifiziert)"
    return tag_link(tag) + (" (verifiziert)" if record["release_verified"] else " (nicht vollständig verifiziert)")


def render(records, latest_release, root=Path(".")):
    records = sorted(records, key=lambda x: (x["run_number"], x["attempt"]), reverse=True)
    require(records, "empty history")
    tag = latest_release["tag_name"]
    require(TAG_RE.fullmatch(tag) and not latest_release.get("draft") and not latest_release.get("prerelease"),
            "unexpected latest release")
    newest = records[0]
    latest_record = next((r for r in records if r["release_tag"] == tag), None)
    verified = bool(latest_record and (latest_record["release_verified"] or latest_record.get("manual_recovery_verified")))
    integrity = ("Build, Validate und Publish bestanden; Assets verifiziert" if latest_record and latest_record["release_verified"]
                 else "GitHub Latest; vollständige Verifikation nicht in der Historie bestätigt")
    if latest_record and latest_record.get("manual_recovery_verified"):
        integrity = "Build und Validate bestanden; manuell veröffentlicht, SHA-256 verifiziert (CI-Publish fehlgeschlagen)"
    label = "Aktueller geprüfter Release (Ausgangsstand)" if verified else "Aktueller GitHub-Release (noch nicht vollständig verifiziert)"
    latest_line = f"**{label}:** {tag_link(tag)} — {integrity}."
    newest_run = f"[{newest['run_number']}.{newest['attempt']}]({run_id_link(newest)})"
    ci_line = f"**Letzter dokumentierter CI-Lauf:** {newest_run} — {LABEL[newest['conclusion']]}."
    managed(root / "README.md", "build-status", latest_line + "\n\n" + ci_line +
            " [Prüfstatus und Build-Historie](BUILD-STATUS.md).")
    lines = ["| GitHub-Lauf | Ergebnis | Build / Validate / Publish | Release |",
             "| --- | --- | --- | --- |"]
    for r in records:
        gates = " / ".join(LABEL[r["jobs"].get(k)] for k in ("build", "validate", "publish"))
        link = f"[{r['run_number']}.{r['attempt']}]({run_id_link(r)})"
        lines.append(f"| {link} | {LABEL[r['conclusion']]} | {gates} | {release_cell(r)} |")
    table = "\n".join(lines)
    managed(root / "CHANGELOG.md", "build-history", latest_line + "\n\n" + table)
    status = ["# Build- und Release-Status", "", latest_line]
    migration_file = root / MIGRATIONS
    migrations = json.loads(migration_file.read_text()) if migration_file.exists() else {}
    if latest_record:
        original = latest_record["head_sha"]
        migration = migrations.get("tags", {}).get(tag, {})
        source = latest_record.get("release_tag_sha") or (migration.get("new_tag_sha") if migration.get("original_ci_sha") == original else None) or original
        status += [f"Release-Quellcommit: [`{source[:12]}`]({BASE}/commit/{source})."]
        if source != original:
            status += [f"Ursprünglicher CI-Quellcommit: `{original}`; Zuordnung nach Metadatenbereinigung in [history-migrations.json](docs/history-migrations.json)."]
    status += ["", ci_line,
              (f"CI-Quellcommit (historisch): `{newest['head_sha']}`." if newest["head_sha"] in migrations.get("commits", {}) else f"CI-Quellcommit: [`{newest['head_sha'][:12]}`]({BASE}/commit/{newest['head_sha']})."),
              f"Letzte Aktualisierung des abgeschlossenen Laufs (UTC): `{clean_text(newest['completed_at'])}`.", "",
              "## Latest-Release: veröffentlichte Assets", "",
              "| Datei | Bytes | GitHub-Digest |", "| --- | ---: | --- |"]
    for a in latest_release.get("assets", []):
        status.append(f"| {clean_text(a['name'])} | {int(a['size'])} | `{clean_text(a.get('digest') or 'nicht angegeben')}` |")
    status += ["", "## Build-Historie", "", table, "",
               "## Fehlgeschlagene Prüfschritte", ""]
    failures = [(r, st) for r in records for st in r["failed_steps"]]
    if failures:
        for r, st in failures:
            status.append(f"- [{r['run_number']}.{r['attempt']}]({run_id_link(r)}): {clean_text(st)}")
    else:
        status.append("Keine fehlgeschlagenen Schritte in der erfassten Historie.")
    status += ["", "Qualitätsberichte und Diagnosen sind im jeweiligen Actions-Lauf verfügbar, sofern deren Aufbewahrungsfrist noch nicht abgelaufen ist.",
               "Die Historie gibt GitHub-Ergebnisse wieder. Bei manueller Wiederherstellung bleiben CI-Fehler sichtbar; die unabhängige Verifikation ist in [release-recoveries.json](docs/release-recoveries.json) dokumentiert.", ""]
    (root / "BUILD-STATUS.md").write_text("\n".join(status))
    dest = root / HISTORY
    dest.parent.mkdir(parents=True, exist_ok=True)
    dest.write_text(json.dumps(records, ensure_ascii=False, indent=2) + "\n")


def save(record, latest, root=Path(".")):
    history = root / HISTORY
    records = json.loads(history.read_text()) if history.exists() else []
    # Repeated completion notification or manual recovery is idempotent.
    records = [r for r in records if (r["run_id"], r["attempt"]) != (record["run_id"], record["attempt"])]
    render(records + [record], latest, root)


def synchronize():
    require(os.environ.get("GITHUB_REPOSITORY") == REPO and
            os.environ.get("GITHUB_REPOSITORY_ID") == str(REPO_ID), "unexpected repository")
    rid = os.environ.get("SOURCE_RUN_ID", "")
    attempt = os.environ.get("SOURCE_ATTEMPT", "")
    require(re.fullmatch(r"[1-9][0-9]*", rid), "invalid run id")
    if attempt:
        require(re.fullmatch(r"[1-9][0-9]*", attempt), "invalid attempt")
        run = api(f"actions/runs/{rid}/attempts/{attempt}")
    else:
        run = api(f"actions/runs/{rid}")
        attempt = str(run["run_attempt"])
    valid_run(run)
    jobs = [job for page in api(f"actions/runs/{rid}/attempts/{attempt}/jobs?per_page=100", True)
            for job in page["jobs"]]
    releases = [r for page in api("releases?per_page=100", True) for r in page]
    # target_commitish can be "main" for releases based on an existing tag.
    # Resolve the actual lightweight tag, never infer provenance from that field.
    run_url = run_url_pattern(rid)
    for release in releases:
        tag = release.get("tag_name", "")
        if TAG_RE.fullmatch(tag) and not release.get("draft") and re.search(rf"{run_url}(?![0-9A-Za-z_])", release.get("body") or ""):
            target = api(f"git/ref/tags/{tag}")["object"]
            if target.get("type") == "commit":
                release["resolved_tag_sha"] = target.get("sha")
    latest = api("releases/latest")
    recoveries = json.loads(RECOVERIES.read_text()) if RECOVERIES.exists() else []
    migrations = json.loads(MIGRATIONS.read_text()) if MIGRATIONS.exists() else {}
    save(make_record(run, jobs, releases, recoveries, migrations), latest)


class ResultTests(unittest.TestCase):
    def setUp(self):
        self.run = {"workflow_id": WORKFLOW_ID, "head_branch": "main", "head_repository": {"full_name": REPO, "id": REPO_ID},
                    "status": "completed", "conclusion": "success", "id": 123,
                    "run_number": 8, "run_attempt": 1, "head_sha": "a" * 40,
                    "updated_at": "2026-12-25T18:00:00Z"}
        tag = "v1.12.0-essential4.3.1-fast-build.7.2"
        self.release = {"tag_name": tag, "target_commitish": "main", "resolved_tag_sha": self.run["head_sha"], "draft": False,
                        "prerelease": False, "body": f"[CI]({BASE}/actions/runs/123/attempts/1)",
                        "assets": [{"name": n, "size": 1} for n in
                                   (f"ghb-{tag[1:]}-ubuntu26.04-amd64",
                                    f"HandBrakeCLI-{tag[1:]}-ubuntu26.04-amd64", "sha256.txt")]}
        self.jobs = [{"name": k, "conclusion": "success", "steps": []} for k in ("build", "validate", "publish")]

    def test_release(self):
        self.assertTrue(make_record(self.run, self.jobs, [self.release])["release_verified"])

    def test_historical_release_after_rename(self):
        self.release["body"] = self.release["body"].replace(REPO, LEGACY_REPO)
        self.run["head_repository"]["full_name"] = LEGACY_REPO
        self.assertTrue(make_record(self.run, self.jobs, [self.release])["release_verified"])
        self.release["body"] = self.release["body"].replace("/runs/123/", "/runs/1234/")
        self.assertIsNone(make_record(self.run, self.jobs, [self.release])["release_tag"])

    def test_historical_wrong_attempt(self):
        self.release["body"] = self.release["body"].replace(REPO, LEGACY_REPO).replace("/attempts/1", "/attempts/2")
        self.assertIsNone(make_record(self.run, self.jobs, [self.release])["release_tag"])

    def test_same_name_foreign_id_rejected(self):
        self.run["head_repository"]["id"] = REPO_ID + 1
        with self.assertRaises(ValueError):
            make_record(self.run, self.jobs, [])

    def test_wrong_tag_provenance(self):
        self.release["resolved_tag_sha"] = "b" * 40
        self.assertIsNone(make_record(self.run, self.jobs, [self.release])["release_tag"])

    def test_explicit_tag_migration(self):
        original = self.run["head_sha"]
        self.release["resolved_tag_sha"] = "b" * 40
        migrations = {"tags": {self.release["tag_name"]: {"original_ci_sha": original, "new_tag_sha": "b" * 40}}}
        record = make_record(self.run, self.jobs, [self.release], migrations=migrations)
        self.assertTrue(record["release_verified"])
        self.assertEqual(record["head_sha"], original)
        self.assertEqual(record["release_tag_sha"], "b" * 40)
        self.release["resolved_tag_sha"] = "c" * 40
        self.assertIsNone(make_record(self.run, self.jobs, [self.release], migrations=migrations)["release_tag"])

    def test_failure_after_publish(self):
        self.run["conclusion"] = "failure"
        self.jobs[-1]["conclusion"] = "failure"
        record = make_record(self.run, self.jobs, [self.release])
        self.assertFalse(record["release_verified"])
        self.assertIsNotNone(record["release_tag"])

    def test_manual_recovery(self):
        self.run["conclusion"] = "failure"
        self.jobs[-1]["conclusion"] = "failure"
        for a in self.release["assets"]:
            a["digest"] = "sha256:" + "b" * 64
        recovery = {"run_id": 123, "attempt": 1, "head_sha": self.run["head_sha"],
                    "release_tag": self.release["tag_name"], "artifact_id": 1,
                    "artifact_digest": "sha256:" + "a" * 64,
                    "assets": {a["name"]: a["digest"] for a in self.release["assets"]}}
        record = make_record(self.run, self.jobs, [self.release], [recovery])
        self.assertTrue(record["manual_recovery_verified"])
        self.assertFalse(record["release_verified"])
        self.release["assets"][0]["digest"] = "sha256:" + "c" * 64
        self.assertFalse(make_record(self.run, self.jobs, [self.release], [recovery])
                         .get("manual_recovery_verified", False))

    def test_stable_zero_requires_verified_source(self):
        tag = "v1.12.0-essential4.3.1-fast-build.8.0"
        self.release["tag_name"] = tag
        self.release["assets"] = [{"name": n, "size": 1} for n in (f"ghb-{tag[1:]}-ubuntu26.04-amd64", f"HandBrakeCLI-{tag[1:]}-ubuntu26.04-amd64", "sha256.txt")]
        self.assertIsNone(make_record(self.run, self.jobs, [self.release])["release_tag"])
        self.release["assets"].append({"name": f"corresponding-source-{tag[1:]}.tar.gz", "size": 123, "digest": "sha256:" + "a" * 64})
        self.release["body"] += "\nSource SHA-256: `" + "a" * 64 + "`"
        self.assertTrue(make_record(self.run, self.jobs, [self.release])["release_verified"])
        self.release["assets"][-1]["digest"] = "sha256:" + "b" * 64
        self.assertIsNone(make_record(self.run, self.jobs, [self.release])["release_tag"])
        self.release["tag_name"] += "-beta.1"
        self.assertIsNone(make_record(self.run, self.jobs, [self.release])["release_tag"])

    def test_known_source_asset_does_not_change_binary_recovery(self):
        tag = SOURCE_ASSET["tag"]
        self.release["tag_name"] = tag
        self.release["assets"] = [{"name": name, "size": 1, "digest": "sha256:" + "b" * 64}
                                  for name in (f"ghb-{tag[1:]}-ubuntu26.04-amd64", f"HandBrakeCLI-{tag[1:]}-ubuntu26.04-amd64", "sha256.txt")]
        self.run["conclusion"] = "failure"
        self.jobs[-1]["conclusion"] = "failure"
        recovery = {"run_id": 123, "attempt": 1, "head_sha": self.run["head_sha"], "release_tag": tag,
                    "artifact_id": 1, "artifact_digest": "sha256:" + "a" * 64,
                    "assets": {a["name"]: a["digest"] for a in self.release["assets"]}}
        self.release["assets"].append(dict(SOURCE_ASSET))
        self.assertTrue(make_record(self.run, self.jobs, [self.release], [recovery])["manual_recovery_verified"])
        self.release["assets"][-1]["digest"] = "sha256:" + "c" * 64
        self.assertIsNone(make_record(self.run, self.jobs, [self.release], [recovery])["release_tag"])

    def test_unexpected_extra_rejected(self):
        self.release["assets"].append({"name": "unexpected.tar.gz", "size": 1})
        self.assertIsNone(make_record(self.run, self.jobs, [self.release])["release_tag"])

    def test_validation_only(self):
        self.jobs[-1]["conclusion"] = "skipped"
        self.assertIsNone(make_record(self.run, self.jobs, [])["release_tag"])

    def test_foreign_run_rejected(self):
        self.run["head_repository"]["full_name"] = "other/repo"
        with self.assertRaises(ValueError):
            make_record(self.run, self.jobs, [])

    def test_render_verified_recovery_and_failed_latest_run(self):
        import tempfile
        with tempfile.TemporaryDirectory() as d:
            root = Path(d)
            (root / "README.md").write_text("<!-- build-status:start -->\n<!-- build-status:end -->\n")
            (root / "CHANGELOG.md").write_text("<!-- build-history:start -->\n<!-- build-history:end -->\n")
            record = make_record(self.run, self.jobs, [self.release])
            record.update(conclusion="failure", release_verified=False, manual_recovery_verified=True)
            newer = dict(record, run_number=9, attempt=2, release_tag=None, manual_recovery_verified=False)
            render([record, newer], self.release, root)
            for path in ("README.md", "CHANGELOG.md", "BUILD-STATUS.md"):
                output = (root / path).read_text()
                self.assertIn("Aktueller geprüfter Release (Ausgangsstand)", output)
                self.assertIn("CI-Publish fehlgeschlagen", output)
                self.assertIn("fehlgeschlagen", output)
            record["manual_recovery_verified"] = False
            render([record, newer], self.release, root)
            for path in ("README.md", "CHANGELOG.md", "BUILD-STATUS.md"):
                output = (root / path).read_text()
                self.assertNotIn("Aktueller geprüfter Release (Ausgangsstand)", output)
                self.assertIn("noch nicht vollständig verifiziert", output)

    def test_idempotent(self):
        import tempfile
        with tempfile.TemporaryDirectory() as d:
            root = Path(d)
            (root / "README.md").write_text("<!-- build-status:start -->\n<!-- build-status:end -->\n")
            (root / "CHANGELOG.md").write_text("<!-- build-history:start -->\n<!-- build-history:end -->\n")
            record = make_record(self.run, self.jobs, [self.release])
            save(record, self.release, root)
            initial = {p.name: p.read_bytes() for p in (root / "README.md", root / "CHANGELOG.md", root / "BUILD-STATUS.md", root / HISTORY)}
            save(record, self.release, root)
            self.assertEqual(initial, {p.name: p.read_bytes() for p in (root / "README.md", root / "CHANGELOG.md", root / "BUILD-STATUS.md", root / HISTORY)})


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()
    if args.self_test:
        suite = unittest.defaultTestLoader.loadTestsFromTestCase(ResultTests)
        raise SystemExit(not unittest.TextTestRunner(verbosity=2).run(suite).wasSuccessful())
    synchronize()
