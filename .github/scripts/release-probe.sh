#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
# Isolated live test of the current GITHUB_TOKEN; never publish the draft.
set -euo pipefail
source .github/scripts/release-ref.sh
repo=${GITHUB_REPOSITORY:?}
sha=${GITHUB_SHA:?}
[[ $GITHUB_REF == refs/heads/main ]]
[[ ${GITHUB_RUN_ID:?} =~ ^[0-9]+$ && ${GITHUB_RUN_ATTEMPT:?} =~ ^[0-9]+$ ]]
tag="ci-release-probe-$GITHUB_RUN_ID-$GITHUB_RUN_ATTEMPT"
latest_before=$(gh api "repos/$repo/releases/latest" --jq .tag_name)
# Fail closed: no possibility of claiming an existing release or tag.
existing_tag=$(release_tag_sha "$repo" "$tag")
[[ -z $existing_tag ]]
probe_releases() {
    gh api --paginate "repos/$repo/releases?per_page=100" --jq ".[] | select(.tag_name == \"$tag\") | [.id, .draft] | @tsv"
}
existing_release=$(probe_releases)
[[ -z $existing_release ]]
tmp=$(mktemp -d)
cleanup() {
    local rc=$? rows id draft actual latest_after tag_status release_status
    trap - EXIT
    set +e
    rows=$(probe_releases)
    if [[ $? -ne 0 ]]; then
        echo "Cannot confirm probe draft status; leaving its tag untouched." >&2
        rc=1
    elif [[ -n $rows ]]; then
        IFS=$'\t' read -r id draft <<< "$rows"
        if [[ $rows == *$'\n'* || ! $id =~ ^[0-9]+$ || $draft != true ]]; then
            echo "Unexpected release state; refusing deletion." >&2
            rc=1
        else
            gh api --method DELETE "repos/$repo/releases/$id" || rc=1
        fi
    fi
    rows=$(probe_releases)
    if [[ $? -eq 0 && -z $rows ]]; then
        actual=$(release_tag_sha "$repo" "$tag")
        if [[ $? -eq 0 && $actual == "$sha" ]]; then
            gh api --method DELETE "repos/$repo/git/refs/tags/$tag" || rc=1
        elif [[ -n $actual ]]; then
            echo "Unexpected probe tag; refusing deletion." >&2
            rc=1
        fi
    else
        rc=1
    fi
    actual=$(release_tag_sha "$repo" "$tag"); tag_status=$?
    rows=$(probe_releases); release_status=$?
    if [[ $tag_status -ne 0 || $release_status -ne 0 || -n $actual || -n $rows ]]; then
        echo "Probe objects remain; inspect $tag." >&2
        rc=1
    fi
    latest_after=$(gh api "repos/$repo/releases/latest" --jq .tag_name) || rc=1
    [[ $latest_after == "$latest_before" ]] || rc=1
    rm -rf -- "$tmp"
    if (( rc == 0 )); then
        echo "Live release preflight passed. Probe draft and tag removed; Latest unchanged: $latest_after."
        printf 'Live release preflight passed; tag, draft, upload, download, SHA-256 and cleanup verified. Latest unchanged: %s\n' "$latest_after" >> "$GITHUB_STEP_SUMMARY"
    fi
    exit "$rc"
}
trap cleanup EXIT
ensure_verified_tag "$repo" "$tag" "$sha"
printf 'HandBrake release permission probe %s\n' "$tag" > "$tmp/probe.txt"
gh release create "$tag" --repo "$repo" --verify-tag --draft --title "Internal release preflight $tag" --notes "Temporary CI probe. Never published; automatically removed."
gh release upload "$tag" "$tmp/probe.txt" --repo "$repo"
gh release view "$tag" --repo "$repo" --json isDraft,assets |
    jq -e '.isDraft and ([.assets[].name] == ["probe.txt"])'
mkdir "$tmp/download"
gh release download "$tag" --repo "$repo" --pattern probe.txt --dir "$tmp/download"
cmp "$tmp/probe.txt" "$tmp/download/probe.txt"
sha256sum "$tmp/probe.txt" "$tmp/download/probe.txt"
[[ $(release_tag_sha "$repo" "$tag") == "$sha" ]]
