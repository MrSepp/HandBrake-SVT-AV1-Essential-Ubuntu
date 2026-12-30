#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Generate and check the build identity shown in the GTK About dialog."""
import argparse
import json
import mmap
import os
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[2]
BUILD = re.compile(r'[1-9][0-9]{0,8}\.(?:0|[1-9][0-9]{0,8})(?:-beta\.[1-9][0-9]{0,8})?')


def identity():
    versions = dict(line.split('=', 1) for line in (ROOT / 'versions.env').read_text().splitlines() if line and not line.startswith('#'))
    release = os.environ.get('RELEASE_BUILD') or 'local'
    if release != 'local' and not BUILD.fullmatch(release):
        raise ValueError(f'Invalid About build number: {release!r}')
    encoder = versions['ESSENTIAL_VERSION']
    ubuntu = versions['UBUNTU_VERSION']
    if not re.fullmatch(r'[0-9]+\.[0-9]+\.[0-9]+(?:-[A-Za-z0-9]+)?', encoder):
        raise ValueError('Invalid Essential version')
    if not re.fullmatch(r'[0-9]+\.[0-9]+', ubuntu):
        raise ValueError('Invalid Ubuntu version')
    return ('HandBrake Essential',
            f'Unofficial HandBrake fork\nSVT-AV1-Essential {encoder}\n'
            f'Ubuntu {ubuntu} LTS (amd64) | Build {release}')


def header():
    name, description = identity()
    return ('/* SPDX-License-Identifier: GPL-2.0-only */\n'
            f'#define HB_ESSENTIAL_FORK_NAME {json.dumps(name)}\n'
            f'#define HB_ESSENTIAL_FORK_DESCRIPTION {json.dumps(description)}\n')


def check(binary):
    # Check the complete display strings (including the label's build number)
    # in the actual executable, without relying on filename or log metadata.
    with binary.open('rb') as f, mmap.mmap(f.fileno(), 0, access=mmap.ACCESS_READ) as data:
        for value in identity():
            if data.find(value.encode('ascii') + b'\0') < 0:
                raise ValueError(f'Missing GTK About identity in {binary}: {value!r}')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest='command', required=True)
    sub.add_parser('header')
    verify = sub.add_parser('check')
    verify.add_argument('binary', type=Path)
    args = parser.parse_args()
    if args.command == 'header':
        print(header(), end='')
    else:
        check(args.binary)
        print('GTK About build identity verified')


if __name__ == '__main__':
    main()
