#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
set -euo pipefail
# shellcheck source=versions.env
source versions.env
source .github/scripts/release-ref.sh
[[ $HANDBRAKE_VERSION =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
[[ $ESSENTIAL_VERSION =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[A-Za-z0-9]+)?$ ]]
[[ $GITHUB_RUN_NUMBER =~ ^[1-9][0-9]*$ && $GITHUB_RUN_ATTEMPT =~ ^[1-9][0-9]*$ ]]
release_build=${RELEASE_BUILD:-$GITHUB_RUN_NUMBER.$GITHUB_RUN_ATTEMPT}
valid_stable_build "$release_build"
tag="v$HANDBRAKE_VERSION-essential$ESSENTIAL_VERSION-build.$release_build"
suffix="${tag#v}-ubuntu$UBUNTU_VERSION-amd64"
gui="ghb-$suffix"
cli="HandBrakeCLI-$suffix"
artifact="ubuntu-amd64-$tag"
source_asset="corresponding-source-${tag#v}.tar.gz"
mkdir release
test -x dist/ghb
test -x dist/HandBrakeCLI
install -m 755 dist/ghb "release/$gui"
install -m 755 dist/HandBrakeCLI "release/$cli"
install -m 644 dist/corresponding-source.tar.gz "release/$source_asset"
(cd release && sha256sum "$gui" "$cli" > sha256.txt && sha256sum "$source_asset" > source.sha256)
{
    printf 'tag=%s\nartifact=%s\n' "$tag" "$artifact"
} >> "$GITHUB_OUTPUT"
cat release/sha256.txt >> "$GITHUB_STEP_SUMMARY"
