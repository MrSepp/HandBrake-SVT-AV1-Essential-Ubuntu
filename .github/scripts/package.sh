#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
set -euo pipefail
# shellcheck source=versions.env
source versions.env
[[ $HANDBRAKE_VERSION =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
[[ $ESSENTIAL_VERSION =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[A-Za-z0-9]+)?$ ]]
[[ $GITHUB_RUN_NUMBER =~ ^[1-9][0-9]*$ && $GITHUB_RUN_ATTEMPT =~ ^[1-9][0-9]*$ ]]
release_build=${RELEASE_BUILD:-$GITHUB_RUN_NUMBER.$GITHUB_RUN_ATTEMPT}
[[ $release_build =~ ^[1-9][0-9]{0,8}\.[1-9][0-9]{0,8}$ ]]
tag="v$HANDBRAKE_VERSION-essential$ESSENTIAL_VERSION-build.$release_build"
suffix="${tag#v}-ubuntu$UBUNTU_VERSION-amd64"
gui="ghb-$suffix"
cli="HandBrakeCLI-$suffix"
artifact="ubuntu-amd64-$tag"
mkdir release
test -x dist/ghb
test -x dist/HandBrakeCLI
install -m 755 dist/ghb "release/$gui"
install -m 755 dist/HandBrakeCLI "release/$cli"
(cd release && sha256sum "$gui" "$cli" > sha256.txt)
{
    printf 'tag=%s\nartifact=%s\n' "$tag" "$artifact"
} >> "$GITHUB_OUTPUT"
cat release/sha256.txt >> "$GITHUB_STEP_SUMMARY"
