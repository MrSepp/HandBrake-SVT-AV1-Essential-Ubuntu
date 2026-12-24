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
- SVT-AV1-Essential $ESSENTIAL_VERSION ([Encoder-Quellstand](https://github.com/nekotrix/SVT-AV1-Essential/tree/$ESSENTIAL_TAG))
- Ubuntu / Xubuntu $UBUNTU_VERSION LTS, x86-64
- Build $build, Versuch $attempt
- [Build und Testergebnisse]($GITHUB_SERVER_URL/$repo/actions/runs/$GITHUB_RUN_ID)
- [Quellstand und Patch]($GITHUB_SERVER_URL/$repo/tree/$GITHUB_SHA)

Beide Ubuntu-Programme stehen unter **Assets** als einzelne native Binärdateien zur Verfügung. Kein separates Programmarchiv nötig.
- \`$gui\` – GTK-Oberfläche.
- \`$cli\` – Kommandozeile.
- \`sha256.txt\` – Prüfsummen beider Dateien.

Nach dem Herunterladen (GitHub überträgt keine Ausführungsrechte):

\`\`\`bash
sha256sum --ignore-missing -c sha256.txt &&
chmod +x "$gui" &&
LC_ALL=C.UTF-8 ./$gui
\`\`\`

| SHA-256 | Datei |
| --- | --- |
$(awk '{printf "| %s | %s |\n", $1, $2}' sha256.txt)

Für die CLI entsprechend \`chmod +x "$cli"\` und \`./$cli --version\` verwenden.

Die angebotenen Source-Code-Archive gehören zu GitHub und sind keine Programm-Downloads.
Die Laufzeitabhängigkeiten und Hinweise stehen in der [README]($GITHUB_SERVER_URL/$repo/blob/$GITHUB_SHA/README.md).

Automatisch geprüft wurden Programmstart, Essential-Version, AV1-10-Bit-Ausgabe aus 8- und 10-Bit-Eingaben unter C- und deutscher Locale einschließlich Dekodierung sowie die Ablehnung eines ungültigen Encoderparameters. Zusätzlich wurde ein 1920x1022-MKV-Profil mit AAC-Passthrough getestet. Keine automatische Übernahme alter PSYEX-Warteschlangen; kein interaktiver GUI- oder Hardwaretest.
NOTES
        gh release create "$tag" --repo "$repo" --target "$GITHUB_SHA" --draft \
            --title "HandBrake $HANDBRAKE_VERSION · Essential $ESSENTIAL_VERSION · Ubuntu $UBUNTU_VERSION · Build $build.$attempt" \
            --notes-file "$tmp/notes.md"
    fi
    # Only an unpublished draft may be repaired. Published files are never overwritten.
    gh release upload "$tag" "$gui" "$cli" sha256.txt --repo "$repo" --clobber
    gh release edit "$tag" --repo "$repo" --draft=false --latest="$latest"
fi

# Check the actual published tag and all three assets. A retry of an already
# published release verifies the same files without modifying the release.
[[ $(gh api "repos/$repo/git/ref/tags/$tag" --jq .object.sha) == "$GITHUB_SHA" ]]
gh release view "$tag" --repo "$repo" --json isDraft,assets,url \
    --jq 'if .isDraft or ([.assets[].name] | length != 3) then error("Release is incomplete") else .url end'
gh release download "$tag" --repo "$repo" --pattern "$gui" --pattern "$cli" --pattern sha256.txt --dir "$tmp"
cmp "$gui" "$tmp/$gui"
cmp "$cli" "$tmp/$cli"
cmp sha256.txt "$tmp/sha256.txt"
printf '[GitHub Release %s](%s/%s/releases/tag/%s)\n' "$tag" "$GITHUB_SERVER_URL" "$repo" "$tag" >> "$GITHUB_STEP_SUMMARY"
