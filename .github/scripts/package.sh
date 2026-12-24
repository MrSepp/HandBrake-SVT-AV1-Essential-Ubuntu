#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
set -euo pipefail
# shellcheck source=versions.env
source versions.env
[[ $HANDBRAKE_VERSION =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
[[ $PSYEX_VERSION =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[A-Za-z0-9]+)?$ ]]
[[ $GITHUB_RUN_NUMBER =~ ^[1-9][0-9]*$ && $GITHUB_RUN_ATTEMPT =~ ^[1-9][0-9]*$ ]]
tag="v$HANDBRAKE_VERSION-psyex$PSYEX_VERSION-build.$GITHUB_RUN_NUMBER.$GITHUB_RUN_ATTEMPT"
suffix="${tag#v}-ubuntu$UBUNTU_VERSION-amd64"
gui="ghb-$suffix"
cli="HandBrakeCLI-$suffix"
artifact="ubuntu-amd64-$tag"
mkdir release
test -x dist/ghb
test -x dist/HandBrakeCLI
install -m 755 dist/ghb "release/$gui"
install -m 755 dist/HandBrakeCLI "release/$cli"
(cd release && sha256sum "$gui" "$cli" > SHA256SUMS)
{
    printf 'tag=%s\nartifact=%s\n' "$tag" "$artifact"
} >> "$GITHUB_OUTPUT"
cat release/SHA256SUMS >> "$GITHUB_STEP_SUMMARY"
