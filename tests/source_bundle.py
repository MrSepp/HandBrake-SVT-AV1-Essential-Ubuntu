#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Offline source-package integration tests: actual archive/hash I/O, no network."""
import importlib.util
import io
import json
from pathlib import Path
import subprocess
import tarfile
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('source_bundle', ROOT/'.github/scripts/source-bundle.py')
bundle = importlib.util.module_from_spec(spec)
spec.loader.exec_module(bundle)


class SourceTests(unittest.TestCase):
    def setUp(self):
        env = patch.dict('os.environ', {'RELEASE_BUILD':'8.1'})
        env.start()
        self.addCleanup(env.stop)
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.repo = self.root/'checkout'
        self.repo.mkdir()
        subprocess.run(['git','init','-q',str(self.repo)], check=True)
        (self.repo/'build.sh').write_text('# test recipe\n')
        subprocess.run(['git','-C',str(self.repo),'add','build.sh'],check=True)
        subprocess.run(['git','-C',str(self.repo),'-c','user.name=fixture','-c','user.email=fixture@example.test','-c','commit.gpgsign=false','commit','-qm','fixture'],check=True)
        self.work = self.root/'work'
        self.downloads = self.work/'src/download'
        self.downloads.mkdir(parents=True)
        self.about = self.work/'src/gtk/src/essential-build-info.h'
        self.about.parent.mkdir(parents=True)
        self.about.write_bytes(bundle.about_header())
        self.cargo = self.root/'cargo'
        crates = self.cargo/'registry/cache/test-registry'
        crates.mkdir(parents=True)
        crate = b'fake Rust package source archive'
        (crates/'example-1.0.0.crate').write_bytes(crate)
        lock = f'''version = 4\n[[package]]\nname = "example"\nversion = "1.0.0"\nsource = "registry+https://github.com/rust-lang/crates.io-index"\nchecksum = "{bundle.digest(crate)}"\n'''.encode()
        dovi = self.downloads/'dovi_tool-libdovi-fixture.tar.gz'
        with tarfile.open(dovi,'w:gz') as tar:
            bundle.tar_add(tar,'libdovi/dolby_vision/Cargo.lock',lock)
        self.lock = self.work/'src/build/contrib/libdovi/dovi/dolby_vision/Cargo.lock'
        self.lock.parent.mkdir(parents=True)
        self.lock.write_bytes(lock)
        source = self.work/'source.tar.bz2'
        source.write_bytes(b'original HandBrake sources')
        pins = self.repo/'source-inputs.json'
        pins.write_text(json.dumps([{'file':'HandBrake-fixture-source.tar.bz2','sha256':bundle.file_digest(source)},{'file':dovi.name,'sha256':bundle.file_digest(dovi)}]))
        self.addCleanup(patch.stopall)
        patch.object(bundle,'ROOT',self.repo).start()
        patch.object(bundle,'INPUTS',pins).start()
        self.gui = self.root/'ghb'; self.gui.write_bytes(b'GUI bytes')
        self.cli = self.root/'HandBrakeCLI'; self.cli.write_bytes(b'CLI bytes')
        self.archive = self.root/'source.tar.gz'
    def create(self):
        bundle.create(self.work,self.cargo,self.archive,self.gui,self.cli)
    def test_create_and_verify_exact_pair(self):
        self.create()
        bundle.verify(self.archive,self.gui,self.cli)
        self.cli.write_bytes(b'wrong executable')
        with self.assertRaisesRegex(ValueError,'other executable'):
            bundle.verify(self.archive,self.gui,self.cli)
    def test_about_header_drift_blocks(self):
        self.about.write_bytes(b'wrong About identity')
        with self.assertRaisesRegex(ValueError,'GTK About header differs'):
            self.create()
    def test_release_build_drift_blocks(self):
        self.create()
        with patch.dict('os.environ',{'RELEASE_BUILD':'999.1'}):
            with self.assertRaisesRegex(ValueError,'another release build'):
                bundle.verify(self.archive,self.gui,self.cli)
    def test_lock_drift_blocks(self):
        self.lock.write_bytes(b'changed lock')
        with self.assertRaisesRegex(ValueError,'lock differs'):
            self.create()
    def test_unexpected_archive_blocks(self):
        (self.downloads/'unexpected.tar.gz').write_bytes(b'extra')
        with self.assertRaisesRegex(ValueError,'archive set changed'):
            self.create()
    def test_missing_crate_blocks(self):
        next(self.cargo.rglob('*.crate')).unlink()
        with self.assertRaisesRegex(ValueError,'missing or changed crate'):
            self.create()


if __name__ == '__main__':
    unittest.main(verbosity=2)
