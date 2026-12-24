#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
set -euo pipefail
# shellcheck source=versions.env
source versions.env
[[ $HANDBRAKE_VERSION =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
[[ $PSYEX_VERSION =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[A-Za-z0-9]+)?$ ]]
[[ $GITHUB_RUN_NUMBER =~ ^[1-9][0-9]*$ && $GITHUB_RUN_ATTEMPT =~ ^[1-9][0-9]*$ ]]
tag="v$HANDBRAKE_VERSION-psyex$PSYEX_VERSION-build.$GITHUB_RUN_NUMBER.$GITHUB_RUN_ATTEMPT"
package="HandBrake-PSYEX-${tag#v}-ubuntu24.04-amd64.tar.gz"
artifact="ubuntu-amd64-$tag"
mkdir release
test -x dist/ghb
test -x dist/HandBrakeCLI
tar -C dist -czf "release/$package" ghb HandBrakeCLI
(cd release && sha256sum "$package" > SHA256SUMS)
{
    printf 'tag=%s\npackage=%s\nartifact=%s\n' "$tag" "$package" "$artifact"
} >> "$GITHUB_OUTPUT"
cat release/SHA256SUMS >> "$GITHUB_STEP_SUMMARY"
