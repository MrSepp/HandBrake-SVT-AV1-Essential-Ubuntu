#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Check stable, beta and local About metadata without compiling HandBrake."""
import importlib.util
import os
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('fork_about', ROOT/'.github/scripts/fork-about.py')
about = importlib.util.module_from_spec(spec)
spec.loader.exec_module(about)


class AboutTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.versions = dict(line.split('=',1) for line in (ROOT/'versions.env').read_text().splitlines() if line and not line.startswith('#'))
        patcher = patch.dict(os.environ, {'RELEASE_BUILD': ''})
        patcher.start()
        self.addCleanup(patcher.stop)

    def test_build_numbers(self):
        for value, expected in [('', 'local'), ('8.1', '8.1'), ('8.1-beta.2', '8.1-beta.2'), ('12.3', '12.3')]:
            with self.subTest(value=value), patch.dict(os.environ, {'RELEASE_BUILD':value}):
                name, description = about.identity()
                self.assertEqual(name, 'HandBrake Essential')
                self.assertEqual(description.splitlines(), [
                    'Unofficial HandBrake fork',
                    'SVT-AV1-Essential '+self.versions['ESSENTIAL_VERSION'],
                    'Ubuntu '+self.versions['UBUNTU_VERSION']+' LTS (amd64) | Build '+expected,
                ])

    def test_invalid_build_labels(self):
        for value in ['8', '8.01', '8.0-beta.0', '8.0\nInjected', '8.0"']:
            with self.subTest(value=value), patch.dict(os.environ, {'RELEASE_BUILD':value}):
                with self.assertRaises(ValueError):
                    about.header()

    def test_generated_c_and_binary_identity(self):
        with patch.dict(os.environ, {'RELEASE_BUILD':'8.1-beta.2'}):
            (self.root/'essential-build-info.h').write_text(about.header())
            (self.root/'main.c').write_text(
                '#include <stdio.h>\n#include "essential-build-info.h"\n'
                'int main(void) { puts(HB_ESSENTIAL_FORK_NAME); puts(HB_ESSENTIAL_FORK_DESCRIPTION); }\n'
            )
            binary = self.root/'about-test'
            subprocess.run(['cc','-std=c11','-Wall','-Wextra','-Werror','-O2',
                            str(self.root/'main.c'),'-o',str(binary)],check=True)
            about.check(binary)
            self.assertEqual(subprocess.check_output([binary],text=True),
                             '\n'.join(about.identity())+'\n')
        with patch.dict(os.environ, {'RELEASE_BUILD':'8.1'}):
            with self.assertRaisesRegex(ValueError,'Missing GTK About identity'):
                about.check(binary)

    def test_ordinary_handbrake_fails_check(self):
        binary = self.root/'unmodified'
        binary.write_bytes(b'HandBrake\x001.12.0\x00Multithreaded video transcoder\x00')
        with self.assertRaisesRegex(ValueError,'Missing GTK About identity'):
            about.check(binary)


if __name__ == '__main__':
    unittest.main(verbosity=2)
