#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
set -euo pipefail
# shellcheck source=versions.env
source versions.env
repo=${GITHUB_REPOSITORY:?}
tag=${TAG:?}
package=${PACKAGE:?}
[[ $tag =~ ^v[0-9]+\.[0-9]+\.[0-9]+-psyex[0-9]+\.[0-9]+\.[0-9]+(-[A-Za-z0-9]+)?-build\.([1-9][0-9]*)\.([1-9][0-9]*)$ ]]
build=${BASH_REMATCH[2]}
attempt=${BASH_REMATCH[3]}
[[ $package == "HandBrake-PSYEX-${tag#v}-ubuntu24.04-amd64.tar.gz" ]]
[[ $tag == "v$HANDBRAKE_VERSION-psyex$PSYEX_VERSION-build.$build.$attempt" ]]
[[ $GITHUB_REF == refs/heads/main ]]
cd release
sha256sum --strict --check SHA256SUMS
[[ $(tar -tzf "$package") == $'ghb\nHandBrakeCLI' ]]
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
tar -xzf "$package" -C "$tmp"
test -x "$tmp/ghb"
test -x "$tmp/HandBrakeCLI"
rm -- "$tmp/ghb" "$tmp/HandBrakeCLI"

# Keep a newer successful build Latest even if an old workflow is re-run.
# Fetch all releases, including any interrupted draft publication.
releases=$(gh api --paginate "repos/$repo/releases?per_page=100" --jq '.[] | [.tag_name, .draft, .prerelease, .target_commitish] | @tsv')
latest=true
existing=none
while IFS=$'\t' read -r other draft prerelease target; do
    if [[ $other == "$tag" ]]; then
        existing=$draft
        if [[ $draft == true && $target != "$GITHUB_SHA" ]]; then
            echo "Draft $tag has an unexpected target commit" >&2
            exit 1
        fi
    fi
    if [[ $draft == false && $prerelease == false && $other =~ -build\.([1-9][0-9]*)\.([1-9][0-9]*)$ ]]; then
        if (( BASH_REMATCH[1] > build || (BASH_REMATCH[1] == build && BASH_REMATCH[2] > attempt) )); then
            latest=false
        fi
    fi
done <<< "$releases"

if [[ $existing != false ]]; then
    if [[ $existing == none ]]; then
        cat > "$tmp/notes.md" <<NOTES
Automatisch nach bestandenem Ubuntu-Build veröffentlicht.

- HandBrake $HANDBRAKE_VERSION
- SVT-AV1-PSYEX $PSYEX_VERSION ([Encoder-Quellstand](https://github.com/BlueSwordM/svt-av1-psyex/tree/$PSYEX_REVISION))
- Ubuntu / Xubuntu 24.04 LTS, x86-64
- Build $build, Versuch $attempt
- [Build und Testergebnisse]($GITHUB_SERVER_URL/$repo/actions/runs/$GITHUB_RUN_ID)
- [Quellstand und Patch]($GITHUB_SERVER_URL/$repo/tree/$GITHUB_SHA)

Das TAR.GZ enthält ausschließlich die beiden ausführbaren Programme \`ghb\` und \`HandBrakeCLI\`.
Vor dem Entpacken im Download-Ordner \`sha256sum -c SHA256SUMS\` ausführen.
Die Laufzeitabhängigkeiten und Hinweise stehen in der [README]($GITHUB_SERVER_URL/$repo/blob/$GITHUB_SHA/README.md).

Automatisch geprüft wurden Programmstart, PSYEX-Version, AV1 in 8 und 10 Bit einschließlich Dekodierung sowie die Ablehnung eines ungültigen Encoderparameters. Kein interaktiver GUI- oder Hardwaretest.
NOTES
        gh release create "$tag" --repo "$repo" --target "$GITHUB_SHA" --draft \
            --title "HandBrake $HANDBRAKE_VERSION · PSYEX $PSYEX_VERSION · Build $build.$attempt" \
            --notes-file "$tmp/notes.md"
    fi
    # Only an unpublished draft may be repaired. Published files are never overwritten.
    gh release upload "$tag" "$package" SHA256SUMS --repo "$repo" --clobber
    gh release edit "$tag" --repo "$repo" --draft=false --latest="$latest"
fi

# Check the actual published tag and both assets. A retry of an already
# published release verifies the same files without modifying the release.
[[ $(gh api "repos/$repo/git/ref/tags/$tag" --jq .object.sha) == "$GITHUB_SHA" ]]
gh release view "$tag" --repo "$repo" --json isDraft,assets,url \
    --jq 'if .isDraft or ([.assets[].name] | length != 2) then error("Release is incomplete") else .url end'
gh release download "$tag" --repo "$repo" --pattern "$package" --pattern SHA256SUMS --dir "$tmp"
cmp "$package" "$tmp/$package"
cmp SHA256SUMS "$tmp/SHA256SUMS"
printf '[GitHub Release %s](%s/%s/releases/tag/%s)\n' "$tag" "$GITHUB_SERVER_URL" "$repo" "$tag" >> "$GITHUB_STEP_SUMMARY"
