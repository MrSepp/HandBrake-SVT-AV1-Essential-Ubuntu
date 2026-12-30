#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
set -euo pipefail
# shellcheck source=versions.env
source versions.env
# shellcheck source=.github/scripts/release-ref.sh
source .github/scripts/release-ref.sh
repo=${GITHUB_REPOSITORY:?}
tag=${TAG:?}
[[ $tag =~ ^v[0-9]+\.[0-9]+\.[0-9]+-essential[0-9]+\.[0-9]+\.[0-9]+(-[A-Za-z0-9]+)?-build\.([1-9][0-9]*)\.(0|[1-9][0-9]*)$ ]]
build=${BASH_REMATCH[2]}
attempt=${BASH_REMATCH[3]}
[[ $tag == "v$HANDBRAKE_VERSION-essential$ESSENTIAL_VERSION-build.$build.$attempt" ]]
[[ $GITHUB_REF == refs/heads/main ]]
suffix="${tag#v}-ubuntu$UBUNTU_VERSION-amd64"
gui="ghb-$suffix"
cli="HandBrakeCLI-$suffix"
source_asset="corresponding-source-${tag#v}.tar.gz"
cd release
# GitHub's artifact ZIP does not preserve executable modes. Verify exact
# file names and bytes without executing code in the release job.
diff -u sha256.txt <(sha256sum "$gui" "$cli")
diff -u source.sha256 <(sha256sum "$source_asset")
source_digest=$(cut -d' ' -f1 source.sha256)
for binary in "$gui" "$cli"; do
    readelf -h "$binary" | grep -F 'Advanced Micro Devices X86-64'
done
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT

# Keep a newer successful build Latest even if an old workflow is re-run.
# Fetch all releases, including any interrupted draft publication.
# Do not create a release for an existing tag pointing anywhere else.
assert_publish_target "$repo" "$tag" "$GITHUB_SHA"
tag_sha=$(release_tag_sha "$repo" "$tag")
releases=$(gh api --paginate "repos/$repo/releases?per_page=100" --jq '.[] | [.tag_name, .draft, .prerelease, .target_commitish] | @tsv')
latest=true
existing=none
while IFS=$'\t' read -r other draft prerelease target; do
    if [[ $other == "$tag" ]]; then
        existing=$draft
        if [[ $draft == true && -z $tag_sha && $target != "$GITHUB_SHA" ]]; then
            echo "Draft $tag has an unexpected target commit" >&2
            exit 1
        fi
    fi
    if [[ $draft == false && $prerelease == false && $other =~ -build\.([1-9][0-9]*)\.(0|[1-9][0-9]*)$ ]]; then
        if (( BASH_REMATCH[1] > build || (BASH_REMATCH[1] == build && BASH_REMATCH[2] > attempt) )); then
            latest=false
        fi
    fi
done <<< "$releases"

verify_assets() {
    local expected_draft=$1 target_dir=$2
    mkdir "$target_dir"
    [[ $(release_tag_sha "$repo" "$tag") == "$GITHUB_SHA" ]]
    gh release view "$tag" --repo "$repo" --json isDraft,assets |
        jq -e --argjson draft "$expected_draft" --arg gui "$gui" --arg cli "$cli" --arg src "$source_asset" '
            .isDraft == $draft and
            ([.assets[].name] | sort) == ([$gui,$cli,"sha256.txt",$src] | sort)
        ' >/dev/null
    gh release download "$tag" --repo "$repo" --pattern "$gui" --pattern "$cli" --pattern sha256.txt --pattern "$source_asset" --dir "$target_dir"
    cmp "$gui" "$target_dir/$gui"
    cmp "$cli" "$target_dir/$cli"
    cmp sha256.txt "$target_dir/sha256.txt"
    cmp "$source_asset" "$target_dir/$source_asset"
}

if [[ $existing != false ]]; then
    # No release is ever created against an implicit or moving target.
    ensure_verified_tag "$repo" "$tag" "$GITHUB_SHA"
    if [[ $existing == none ]]; then
        cat > "$tmp/notes.md" <<NOTES
**HandBrake $HANDBRAKE_VERSION · SVT-AV1-Essential $ESSENTIAL_VERSION · Ubuntu $UBUNTU_VERSION LTS (amd64)**

- \`$gui\` — GTK-Oberfläche
- \`$cli\` — Kommandozeile
- \`sha256.txt\` — SHA-256-Prüfsummen
- \`$source_asset\` — geprüfter zugehöriger Quellcode, SHA-256: \`$source_digest\`

GUI starten (im Download-Ordner):

\`\`\`bash
sha256sum --ignore-missing -c sha256.txt &&
chmod +x "$gui" &&
./$gui
\`\`\`

AV1-10-Bit-Ausgabe; 8- und 10-Bit-Eingaben. Getestet in sauberer Ubuntu-26.04-Laufzeitumgebung: GTK-Start, CLI, AVX2 und automatisches SIMD, Locale, Encode/Decode, HDR10, Film Grain, VFR, HLG, AAC-Passthrough, SRT, unabhängige AV1-Decoder und Größen-/Qualitätsvergleich mit Build 7.1 und RF32/LP6 in 1080p sowie PQ gegen Build 8.0, AV1-Eingabe und libdovi-C-API-Smoke-Test. Kein interaktiver GUI-, Hardware- oder stundenlanger Langzeittest.

[Changelog]($GITHUB_SERVER_URL/$repo/blob/main/CHANGELOG.md) · [Installation und Kompatibilität]($GITHUB_SERVER_URL/$repo/blob/main/README.md) · [Quellstand]($GITHUB_SERVER_URL/$repo/tree/$GITHUB_SHA) · [Encoder](https://github.com/nekotrix/SVT-AV1-Essential/tree/$ESSENTIAL_TAG) · [CI-Lauf und Versuch]($GITHUB_SERVER_URL/$repo/actions/runs/$GITHUB_RUN_ID/attempts/$GITHUB_RUN_ATTEMPT) · [Build-Historie]($GITHUB_SERVER_URL/$repo/blob/main/BUILD-STATUS.md)
NOTES
        echo "Creating draft release for verified existing tag $tag."
        gh release create "$tag" --repo "$repo" --verify-tag --draft \
            --title "HandBrake $HANDBRAKE_VERSION · Essential $ESSENTIAL_VERSION · Ubuntu $UBUNTU_VERSION · Build $build.$attempt" \
            --notes-file "$tmp/notes.md"
    fi
    # Only an unpublished draft may be repaired. Published files are never overwritten.
    echo "Uploading tested assets to draft $tag."
    gh release upload "$tag" "$gui" "$cli" sha256.txt "$source_asset" --repo "$repo" --clobber
    verify_assets true "$tmp/draft"
    echo "Promoting verified draft $tag."
    gh release edit "$tag" --repo "$repo" --draft=false --latest="$latest"
fi

# Check the actual published tag and all four assets. A retry of an already
# published release verifies the same files without modifying the release.
[[ $(release_tag_sha "$repo" "$tag") == "$GITHUB_SHA" ]]
verify_assets false "$tmp/published"
printf '[GitHub Release %s](%s/%s/releases/tag/%s)\n' "$tag" "$GITHUB_SERVER_URL" "$repo" "$tag" >> "$GITHUB_STEP_SUMMARY"
