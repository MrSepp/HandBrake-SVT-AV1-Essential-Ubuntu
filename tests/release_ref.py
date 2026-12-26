#!/usr/bin/env python3
"""Offline regression tests for exact tags, permissions guard and release transaction."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
SHA = "a" * 40
OTHER = "b" * 40
TAG = "v1.12.0-essential4.3.1-fast-build.8.0"
GUI = f"ghb-{TAG[1:]}-ubuntu26.04-amd64"
CLI = f"HandBrakeCLI-{TAG[1:]}-ubuntu26.04-amd64"
SOURCE = f"corresponding-source-{TAG[1:]}.tar.gz"
# Mock the external gh process, retaining state across separate invocations.
MOCK = r'''#!/usr/bin/env python3
import json, os, sys, shutil
from pathlib import Path
p=Path(os.environ["MOCK_STATE"])
s=json.loads(p.read_text()); a=sys.argv[1:]; s["calls"].append(a)
def out(value): print(json.dumps(value) if not isinstance(value,str) else value)
def fail(): p.write_text(json.dumps(s)); sys.exit(1)
def value(flag): return a[a.index(flag)+1]
if a[0]=="api":
    endpoint=next(x for x in a if x.startswith("repos/"))
    if "/git/matching-refs/tags/" in endpoint:
        tag=endpoint.split("/tags/")[1]
        out([{"ref":"refs/tags/"+tag,"object":{"type":"commit","sha":s["tag"]}}] if s["tag"] else [])
    elif "/git/ref/heads/main" in endpoint: out(s["head"])
    elif "/git/commits/" in endpoint: out(endpoint.rsplit("/",1)[1])
    elif "/git/trees/" in endpoint:
        sha=endpoint.split("/git/trees/")[1].split("?")[0]
        out({"truncated":False,"tree":[{"path":".github/workflows","type":"tree","sha":s["trees"][sha]}]})
    elif endpoint.endswith("/git/refs") and "POST" in a:
        if s.get("deny_tag"): fail()
        s["tag"]=next(x[4:] for x in a if x.startswith("sha=")); out(s["tag"])
    elif "/releases?" in endpoint:
        if s.get("release") is not None:
            out(s["tag_name"]+"\t"+("true" if s["release"] else "false")+"\tfalse\t"+s.get("target","main"))
        if s.get("newer"): out("v1.12.0-essential4.3.1-fast-build.99.1\tfalse\tfalse\tmain")
    else: fail()
elif a[:2]==["release","create"]:
    if "--verify-tag" not in a or "--target" in a or not s["tag"] or s["release"] is not None: fail()
    s["release"]=True
elif a[:2]==["release","upload"]:
    if s["release"] is not True: fail()
    s["assets"]=a[3:7]
elif a[:2]==["release","view"]:
    out({"isDraft":s["release"],"assets":[{"name":n} for n in s["assets"]]})
elif a[:2]==["release","download"]:
    for n in s["assets"]:
        dest=Path(value("--dir"))/n
        shutil.copyfile(n,dest)
        if s.get("tamper") and n.startswith("ghb-"): dest.write_bytes(b"corrupt")
        if s.get("tamper_source") and n.startswith("corresponding-source-"): dest.write_bytes(b"corrupt source")
elif a[:2]==["release","edit"]:
    if s["release"] is not True: fail()
    s["release"]=False
else: fail()
p.write_text(json.dumps(s))
'''

class ReleaseTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        mock = self.root / "gh"
        mock.write_text(MOCK)
        mock.chmod(0o755)
        self.state = self.root / "state.json"
        self.s = {"tag": "", "head": SHA, "trees": {SHA:"1"*40,OTHER:"1"*40},
                  "tag_name": TAG, "release": None, "assets": [], "calls": []}
        self.env = dict(os.environ, PATH=str(self.root)+os.pathsep+os.environ["PATH"],
                        MOCK_STATE=str(self.state), GITHUB_SHA=SHA, TAG=TAG,
                        GITHUB_REPOSITORY="owner/repo", GITHUB_REF="refs/heads/main",
                        GITHUB_SERVER_URL="https://github.com", GITHUB_RUN_ID="123",
                        GITHUB_RUN_ATTEMPT="1", GITHUB_STEP_SUMMARY=str(self.root/"summary"))
        (self.root/".github").symlink_to(ROOT/".github", target_is_directory=True)
        shutil.copyfile(ROOT/"versions.env", self.root/"versions.env")
        rel=self.root/"release";rel.mkdir()
        # Real ELF architecture checks and SHA-256; no executable runs.
        for n in (GUI, CLI): shutil.copyfile("/bin/true", rel/n)
        (rel/"sha256.txt").write_bytes(subprocess.check_output(["sha256sum",GUI,CLI],cwd=rel))
        (rel/SOURCE).write_bytes(b"fixture source archive, independently verified by validation job")
        (rel/"source.sha256").write_bytes(subprocess.check_output(["sha256sum",SOURCE],cwd=rel))
    def run_script(self, script, success=True):
        self.state.write_text(json.dumps(self.s))
        p=subprocess.run(["bash","-euo","pipefail","-c",script],cwd=self.root,env=self.env,
                         text=True,capture_output=True)
        self.s=json.loads(self.state.read_text())
        self.assertEqual(p.returncode==0,success,p.stdout+"\n"+p.stderr)
        return p
    def guard(self, success=True):
        return self.run_script('source .github/scripts/release-ref.sh; assert_publish_target "$GITHUB_REPOSITORY" "$TAG" "$GITHUB_SHA"',success)
    def publish(self, success=True):
        return self.run_script("bash .github/scripts/publish.sh",success)
    def release_calls(self):
        return [a[1] for a in self.s["calls"] if a[0]=="release"]
    def test_stable_and_beta_version_rules(self):
        self.run_script('source .github/scripts/release-ref.sh; validate_build_request 8.0 true refs/heads/main; validate_build_request 8.1 false refs/heads/main; validate_build_request 8.0-beta.1 false refs/heads/candidate/8.0')
        for version, publish, ref in (("8.0-beta.1", "true", "refs/heads/candidate/8.0"),
                                      ("8.0-beta.1", "false", "refs/heads/main"),
                                      ("8.0", "true", "refs/heads/candidate/8.0"),
                                      ("8.00", "true", "refs/heads/main"),
                                      ("8.0-beta.0", "false", "refs/heads/candidate/8.0")):
            self.run_script(f'source .github/scripts/release-ref.sh; validate_build_request {version} {publish} {ref}', False)
    def test_source_corruption_prevents_promotion(self):
        self.s["tamper_source"]=True
        self.publish(False)
        self.assertNotIn("edit",self.release_calls())
    def test_missing_source_prevents_tag_creation(self):
        (self.root / "release" / SOURCE).unlink()
        self.publish(False)
        self.assertFalse(self.release_calls())
    def test_head(self):
        self.guard()
        self.assertFalse(any("POST" in a for a in self.s["calls"]))
    def test_docs_only_advance(self):
        self.s["head"]=OTHER
        self.guard()
    def test_workflow_advance_blocks(self):
        self.s["head"]=OTHER;self.s["trees"][OTHER]="2"*40
        result=self.publish(False)
        self.assertIn(".github/workflows differs",result.stderr)
        self.assertFalse(self.release_calls())
    def test_existing_exact_tag_allows_workflow_advance(self):
        self.s["head"]=OTHER;self.s["trees"][OTHER]="2"*40;self.s["tag"]=SHA
        self.publish()
        self.assertFalse(any("POST" in a for a in self.s["calls"]))
    def test_wrong_tag_never_moves(self):
        self.s["tag"]=OTHER
        self.publish(False)
        self.assertEqual(self.s["tag"],OTHER)
        self.assertFalse(self.release_calls())
    def test_tag_denied_no_draft(self):
        self.s["deny_tag"]=True
        self.publish(False)
        self.assertFalse(self.release_calls())
    def test_complete_release_transaction(self):
        self.publish()
        self.assertEqual(self.s["tag"],SHA)
        self.assertFalse(self.s["release"])
        self.assertEqual(self.release_calls(),["create","upload","view","download","edit","view","download"])
    def test_corrupt_asset_prevents_promotion(self):
        self.s["tamper"]=True
        self.publish(False)
        self.assertTrue(self.s["release"])
        self.assertNotIn("edit",self.release_calls())
    def test_newer_latest_preserved(self):
        self.s["newer"]=True
        self.publish()
        self.assertTrue(any("--latest=false" in a for a in self.s["calls"]))
    def test_published_retry_only_reads(self):
        self.s.update(tag=SHA,release=False,assets=[GUI,CLI,"sha256.txt",SOURCE])
        self.publish()
        self.assertEqual(self.release_calls(),["view","download"])
    def test_resume_existing_draft(self):
        self.s.update(tag=SHA,release=True,assets=[])
        self.publish()
        self.assertNotIn("create",self.release_calls())
        self.assertFalse(self.s["release"])

if __name__=="__main__":
    unittest.main(verbosity=2)
