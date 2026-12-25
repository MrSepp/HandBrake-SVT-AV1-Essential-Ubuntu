#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
set -euo pipefail
# shellcheck source=versions.env
source versions.env
repo=${GITHUB_REPOSITORY:?}
tag=${TAG:?}
[[ $tag =~ ^v[0-9]+\.[0-9]+\.[0-9]+-essential[0-9]+\.[0-9]+\.[0-9]+(-[A-Za-z0-9]+)?-build\.([1-9][0-9]*)\.([1-9][0-9]*)$ ]]
build=${BASH_REMATCH[2]}
attempt=${BASH_REMATCH[3]}
[[ $tag == "v$HANDBRAKE_VERSION-essential$ESSENTIAL_VERSION-build.$build.$attempt" ]]
[[ $GITHUB_REF == refs/heads/main ]]
suffix="${tag#v}-ubuntu$UBUNTU_VERSION-amd64"
gui="ghb-$suffix"
cli="HandBrakeCLI-$suffix"
cd release
# GitHub's artifact ZIP does not preserve executable modes. Verify exact
# file names and bytes without executing code in the release job.
diff -u sha256.txt <(sha256sum "$gui" "$cli")
for binary in "$gui" "$cli"; do
    readelf -h "$binary" | grep -F 'Advanced Micro Devices X86-64'
done
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT

# Keep a newer successful build Latest even if an old workflow is re-run.
# Fetch all releases, including any interrupted draft publication.
# Do not create a release for an existing tag pointing anywhere else.
tag_sha=$(gh api "repos/$repo/git/matching-refs/tags/$tag" |
    jq -r --arg ref "refs/tags/$tag" '.[] | select(.ref == $ref) | .object.sha')
[[ -z $tag_sha || $tag_sha == "$GITHUB_SHA" ]]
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

verify_assets() {
    local expected_draft=$1 target_dir=$2
    mkdir "$target_dir"
    gh release view "$tag" --repo "$repo" --json isDraft,assets,targetCommitish |
        jq -e --argjson draft "$expected_draft" --arg commit "$GITHUB_SHA" --arg gui "$gui" --arg cli "$cli" '
            .isDraft == $draft and
            (if $draft then .targetCommitish == $commit else true end) and
            ([.assets[].name] | sort) == ([$gui,$cli,"sha256.txt"] | sort)
        ' >/dev/null
    gh release download "$tag" --repo "$repo" --pattern "$gui" --pattern "$cli" --pattern sha256.txt --dir "$target_dir"
    cmp "$gui" "$target_dir/$gui"
    cmp "$cli" "$target_dir/$cli"
    cmp sha256.txt "$target_dir/sha256.txt"
}

if [[ $existing != false ]]; then
    if [[ $existing == none ]]; then
        cat > "$tmp/notes.md" <<NOTES
**HandBrake $HANDBRAKE_VERSION · SVT-AV1-Essential $ESSENTIAL_VERSION · Ubuntu $UBUNTU_VERSION LTS (amd64)**

- \`$gui\` — GTK-Oberfläche
- \`$cli\` — Kommandozeile
- \`sha256.txt\` — SHA-256-Prüfsummen

GUI starten (im Download-Ordner):

\`\`\`bash
sha256sum --ignore-missing -c sha256.txt &&
chmod +x "$gui" &&
./$gui
\`\`\`

AV1-10-Bit-Ausgabe; 8- und 10-Bit-Eingaben. Getestet in sauberer Ubuntu-26.04-Laufzeitumgebung: GTK-Start, CLI, AVX2 und automatisches SIMD, Locale, Encode/Decode, HDR10, Film Grain, VFR, HLG, AAC-Passthrough, SRT, unabhängige AV1-Decoder und Größen-/Qualitätsvergleich mit Build 7.1. Kein interaktiver GUI-, Hardware- oder stundenlanger Langzeittest.

[Changelog]($GITHUB_SERVER_URL/$repo/blob/main/CHANGELOG.md) · [Installation und Kompatibilität]($GITHUB_SERVER_URL/$repo/blob/main/README.md) · [Quellstand]($GITHUB_SERVER_URL/$repo/tree/$GITHUB_SHA) · [Encoder](https://github.com/nekotrix/SVT-AV1-Essential/tree/$ESSENTIAL_TAG) · [CI-Lauf und Versuch]($GITHUB_SERVER_URL/$repo/actions/runs/$GITHUB_RUN_ID/attempts/$GITHUB_RUN_ATTEMPT) · [Build-Historie]($GITHUB_SERVER_URL/$repo/blob/main/BUILD-STATUS.md)
NOTES
        gh release create "$tag" --repo "$repo" --target "$GITHUB_SHA" --draft \
            --title "HandBrake $HANDBRAKE_VERSION · Essential $ESSENTIAL_VERSION · Ubuntu $UBUNTU_VERSION · Build $build.$attempt" \
            --notes-file "$tmp/notes.md"
    fi
    # Only an unpublished draft may be repaired. Published files are never overwritten.
    gh release upload "$tag" "$gui" "$cli" sha256.txt --repo "$repo" --clobber
    verify_assets true "$tmp/draft"
    gh release edit "$tag" --repo "$repo" --draft=false --latest="$latest"
fi

# Check the actual published tag and all three assets. A retry of an already
# published release verifies the same files without modifying the release.
[[ $(gh api "repos/$repo/git/ref/tags/$tag" --jq .object.sha) == "$GITHUB_SHA" ]]
verify_assets false "$tmp/published"
printf '[GitHub Release %s](%s/%s/releases/tag/%s)\n' "$tag" "$GITHUB_SERVER_URL" "$repo" "$tag" >> "$GITHUB_STEP_SUMMARY"
