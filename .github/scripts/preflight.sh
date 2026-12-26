#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
# Run explicitly before a future push. Never pushes, publishes or dispatches.
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
cd "$root"
[[ -d candidate ]] || { echo "First run: bash build.sh --compile-only" >&2; exit 1; }
[[ ! -e diagnostics ]] || { echo "Move existing diagnostics/ before validation" >&2; exit 1; }
mkdir diagnostics
if [[ ! -f candidate/sha256.txt ]]; then
    (cd candidate && sha256sum ghb HandBrakeCLI > sha256.txt)
fi
(cd candidate && diff -u sha256.txt <(sha256sum ghb HandBrakeCLI))
bash .github/scripts/post-compile.sh candidate diagnostics
python3 .github/scripts/source-bundle.py verify --package candidate/corresponding-source.tar.gz --gui candidate/ghb --cli candidate/HandBrakeCLI
bash .github/scripts/reference.sh reference
docker pull ubuntu:26.04
image=$(docker image inspect ubuntu:26.04 --format '{{index .RepoDigests 0}}')
printf 'Runtime image: %s\n' "$image" | tee diagnostics/runtime-image.log
docker run --rm --cap-add=SYS_PTRACE \
    -v "$root:/repo:ro" -v "$root/diagnostics:/diagnostics" \
    "$image" bash /repo/.github/scripts/runtime.sh
(cd candidate && diff -u sha256.txt <(sha256sum ghb HandBrakeCLI))
echo "Candidate passed the clean-runtime quality gate. No push performed."
