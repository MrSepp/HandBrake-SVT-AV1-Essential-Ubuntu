#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Capture the exact source inputs of a completed Essential build and verify them."""
import argparse
import gzip
import hashlib
import io
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tarfile
import tempfile
import tomllib

ROOT = Path(__file__).resolve().parents[2]
INPUTS = ROOT / 'docs/source-inputs.json'
SHA = re.compile(r'[0-9a-f]{64}\Z')
ABOUT = Path(__file__).with_name('fork-about.py')
ABOUT_SOURCE = 'generated/essential-build-info.h'


def about_header():
    return subprocess.check_output([sys.executable, str(ABOUT), 'header'])


def release_build():
    return os.environ.get('RELEASE_BUILD') or 'local'


def require(ok, message):
    if not ok:
        raise ValueError(message)


def digest(data):
    return hashlib.sha256(data).hexdigest()


def file_digest(path):
    with path.open('rb') as f:
        return hashlib.file_digest(f, 'sha256').hexdigest()


def archive_inputs():
    entries = json.loads(INPUTS.read_text())
    result = {}
    for e in entries:
        name = e['file']
        require(name == Path(name).name and name not in result and SHA.fullmatch(e['sha256']), 'invalid source pin')
        result[name] = e['sha256']
    require(len(result) >= 2, 'missing source inputs')
    return result


def lock_from_archive(data):
    with tarfile.open(fileobj=io.BytesIO(data), mode='r:*') as archive:
        members = [m for m in archive.getmembers() if m.isfile() and m.name.endswith('/dolby_vision/Cargo.lock')]
        require(len(members) == 1, 'expected exactly one libdovi lockfile')
        return archive.extractfile(members[0]).read()


def crate_pins(lock):
    pins = {}
    for item in tomllib.loads(lock.decode())['package']:
        source = item.get('source')
        if source is None:
            continue  # root package is in the libdovi source archive
        require(source == 'registry+https://github.com/rust-lang/crates.io-index', 'unhandled Cargo source')
        name = f"{item['name']}-{item['version']}.crate"
        require(name == Path(name).name and SHA.fullmatch(item['checksum']) and name not in pins, 'invalid crate pin')
        pins[name] = item['checksum']
    require(pins, 'empty crate lock')
    return pins


def recipe_archive():
    # Git tracks the exact build source without Git author metadata or untracked files.
    return subprocess.check_output(['git', 'archive', '--format=tar', 'HEAD'], cwd=ROOT)


def revision():
    return subprocess.check_output(['git', 'rev-parse', 'HEAD'], cwd=ROOT, text=True).strip()


def binaries(gui, cli):
    return {'ghb': file_digest(gui), 'HandBrakeCLI': file_digest(cli)}


def tar_add(tar, name, data):
    member = tarfile.TarInfo(name)
    member.size = len(data)
    member.mode = 0o644
    tar.addfile(member, io.BytesIO(data))


def create(work, cargo, output, gui, cli):
    pins = archive_inputs()
    downloads = work / 'src/download'
    expected_downloads = {n for n in pins if not n.startswith('HandBrake-')}
    actual = {p.name for p in downloads.iterdir() if p.is_file()}
    require(actual == expected_downloads, f'contrib archive set changed: missing {expected_downloads-actual}; extra {actual-expected_downloads}')
    sources = {}
    for name, sha in pins.items():
        path = work / 'source.tar.bz2' if name.startswith('HandBrake-') else downloads / name
        data = path.read_bytes()
        require(digest(data) == sha, f'source checksum changed: {name}')
        sources[f'archives/{name}'] = data
    dovi = next(n for n in sources if n.startswith('archives/dovi_tool-libdovi-'))
    lock = lock_from_archive(sources[dovi])
    built = list((work / 'src/build/contrib/libdovi').rglob('dolby_vision/Cargo.lock'))
    require(len(built) == 1 and built[0].read_bytes() == lock, 'compiled libdovi lock differs from pinned archive')
    sources['crates/Cargo.lock'] = lock
    for name, sha in crate_pins(lock).items():
        matches = [p for p in (cargo / 'registry/cache').glob(f'*/{name}') if file_digest(p) == sha]
        require(matches, f'missing or changed crate: {name}')
        sources[f'crates/{name}'] = matches[0].read_bytes()
    sources['build-recipes.tar'] = recipe_archive()
    generated = (work / 'src/gtk/src/essential-build-info.h').read_bytes()
    require(generated == about_header(), 'generated GTK About header differs from the requested build')
    sources[ABOUT_SOURCE] = generated
    manifest = {'source_commit': revision(), 'release_build': release_build(), 'program_sha256': binaries(gui, cli),
                'files': {n: digest(data) for n, data in sorted(sources.items())}}
    sources['SOURCE-INDEX.json'] = (json.dumps(manifest, indent=2, sort_keys=True)+'\n').encode()
    sources['SOURCE-INDEX.md'] = ("# Corresponding source\n\nOriginal checked HandBrake, SVT and contrib archives, the libdovi lock and crate sources, and the exact Git checkout as build-recipes.tar (no Git author metadata). Upstream license files are in the archives and COPYING in the checkout. The index records the source commit, release build number and two compiled binary hashes. The generated GTK About header is included as compiled source. System toolchain and Ubuntu system libraries are not bundled. For rebuild instructions see BUILD.md in build-recipes.tar. Original archive names/checksums are documented in docs/source-inputs.json in that checkout.\n").encode()
    # Reproducible archive metadata; no copy of build logs, credentials or binaries.
    with output.open('xb') as raw, gzip.GzipFile(filename='', mode='wb', fileobj=raw, mtime=0) as zipped, tarfile.open(fileobj=zipped, mode='w|') as tar:
        for name, data in sorted(sources.items()):
            tar_add(tar, name, data)
    verify(output, gui, cli)


def verify(package, gui, cli):
    # Read, never extract, untrusted archive members. Require an exact file set and proven bytes.
    with tarfile.open(package, 'r:gz') as tar:
        members = tar.getmembers()
        names = {m.name for m in members}
        require(len(names) == len(members) and all(m.isfile() and not m.name.startswith('/') and '..' not in Path(m.name).parts for m in members), 'unsafe or duplicate source archive member')
        def read(name):
            return tar.extractfile(name).read()
        manifest = json.loads(read('SOURCE-INDEX.json'))
        require(manifest['source_commit'] == revision(), 'source bundle belongs to another commit')
        require(manifest.get('release_build') == release_build(), 'source bundle belongs to another release build')
        require(manifest['program_sha256'] == binaries(gui, cli), 'source bundle belongs to other executable bytes')
        expected = {f'archives/{name}': sha for name, sha in archive_inputs().items()}
        dovi = next(n for n in expected if n.startswith('archives/dovi_tool-libdovi-'))
        lock = lock_from_archive(read(dovi))
        expected['crates/Cargo.lock'] = digest(lock)
        expected.update({f'crates/{n}': sha for n, sha in crate_pins(lock).items()})
        expected['build-recipes.tar'] = digest(recipe_archive())
        expected[ABOUT_SOURCE] = digest(about_header())
        require(manifest['files'] == expected and names == set(expected) | {'SOURCE-INDEX.json','SOURCE-INDEX.md'}, 'source manifest/file set mismatch')
        for name, sha in expected.items():
            require(digest(read(name)) == sha, f'wrong source checksum: {name}')
    print(f'Corresponding source verified: {len(expected)} checked source files; SHA-256 {file_digest(package)}')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('mode', choices=['create','verify'])
    parser.add_argument('--package', type=Path, required=True)
    parser.add_argument('--gui', type=Path, required=True)
    parser.add_argument('--cli', type=Path, required=True)
    parser.add_argument('--work', type=Path)
    parser.add_argument('--cargo', type=Path, default=Path.home()/'.cargo')
    args = parser.parse_args()
    if args.mode == 'create':
        require(args.work is not None, 'create requires --work')
        create(args.work, args.cargo, args.package, args.gui, args.cli)
    else:
        verify(args.package, args.gui, args.cli)


if __name__ == '__main__':
    main()
