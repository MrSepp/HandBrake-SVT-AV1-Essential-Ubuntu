#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
set -euo pipefail
# Deliberately pinned, not "latest": changing the reference is a reviewed change.
tag=v1.12.0-essential4.3.1-fast-build.7.1
asset=HandBrakeCLI-1.12.0-essential4.3.1-fast-build.7.1-ubuntu26.04-amd64
digest=e2b9b3462ca5461988c2f72310a34bcb0c82cce88d821ddff3340164271d746f
repo=${GITHUB_REPOSITORY:-MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu}
out=${1:?reference output directory}
mkdir -p "$out"
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
gh release download "$tag" --repo "$repo" --pattern "$asset" --dir "$tmp"
printf '%s  %s\n' "$digest" "$tmp/$asset" | sha256sum -c -
install -m 755 "$tmp/$asset" "$out/HandBrakeCLI"
printf '%s  HandBrakeCLI\n' "$digest" > "$out/sha256.txt"

# Separate practical baseline; the original Build 7.1 reference stays pinned.
practice_tag=v1.12.0-essential4.3.1-fast-build.7.3
practice_asset=HandBrakeCLI-1.12.0-essential4.3.1-fast-build.7.3-ubuntu26.04-amd64
practice_digest=b4f7f0a2819effc129498de6e76ae65dbb4b635a5da1765154fe2458f6480e4c
gh release download "$practice_tag" --repo "$repo" --pattern "$practice_asset" --dir "$tmp"
printf '%s  %s\n' "$practice_digest" "$tmp/$practice_asset" | sha256sum -c -
install -m 755 "$tmp/$practice_asset" "$out/HandBrakeCLI-7.3"
printf '%s  HandBrakeCLI-7.3\n' "$practice_digest" >> "$out/sha256.txt"
