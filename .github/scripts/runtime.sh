#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
set -euo pipefail
here=$(cd -- "$(dirname -- "$0")/../.." && pwd)
# shellcheck source=versions.env
source "$here/versions.env"
# shellcheck source=/dev/null
source /etc/os-release
[[ $ID == ubuntu && $VERSION_ID == "$UBUNTU_VERSION" && $(uname -m) == x86_64 ]]
export DEBIAN_FRONTEND=noninteractive LC_ALL=C.UTF-8
cat /etc/os-release
apt-get update
xargs apt-get install -y --no-install-recommends < "$here/runtime-dependencies.txt"
# Check before installing ANY testing/development tools, so they cannot mask
# a missing runtime dependency.
ldd --version
dpkg-query -W -f='${Package}\t${Version}\n'
(cd "$here/reference" && sha256sum -c sha256.txt)
for app in candidate/ghb candidate/HandBrakeCLI reference/HandBrakeCLI reference/HandBrakeCLI-8.0; do
    name=${app//\//_}
    ldd "$here/$app" | tee "/diagnostics/$name.runtime-ldd.log"
    if grep -Ei 'not found|libSvtAv1Enc' "/diagnostics/$name.runtime-ldd.log"; then exit 1; fi
done
# Only after dependency resolution succeeds, install the test harness tools.
apt-get install -y --no-install-recommends binutils ffmpeg gdb gcc libc6-dev locales python3 xauth xvfb x11-utils dbus-x11 fonts-dejavu-core time
locale-gen de_DE.UTF-8
TEST_LOG_DIR=/diagnostics bash "$here/test.sh" "$here/candidate"

python3 "$here/tests/quality.py" --self-test
python3 "$here/tests/quality.py" \
    --candidate "$here/candidate/HandBrakeCLI" \
    --reference "$here/reference/HandBrakeCLI" \
    --practice-reference "$here/reference/HandBrakeCLI-8.0" --diagnostics /diagnostics
