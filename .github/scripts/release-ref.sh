#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
# Shared release ref checks. Source this file; callers enable set -euo pipefail.

valid_stable_build() {
    [[ $1 =~ ^[1-9][0-9]{0,8}\.(0|[1-9][0-9]{0,8})$ ]]
}

valid_beta_build() {
    [[ $1 =~ ^[1-9][0-9]{0,8}\.(0|[1-9][0-9]{0,8})-beta\.[1-9][0-9]{0,8}$ ]]
}

validate_build_request() {
    local build=$1 publish=$2 ref=$3
    if valid_beta_build "$build"; then
        [[ $publish == false && $ref == refs/heads/candidate/* ]]
    elif valid_stable_build "$build"; then
        [[ $ref == refs/heads/main ]]
    else
        return 1
    fi
}

release_tag_sha() {
    local repo=$1 tag=$2
    gh api "repos/$repo/git/matching-refs/tags/$tag" |
        jq -er --arg ref "refs/tags/$tag" '
            [.[] | select(.ref == $ref)] |
            if length == 0 then ""
            elif length == 1 and .[0].object.type == "commit" then .[0].object.sha
            else error("Expected one lightweight commit tag") end'
}

workflow_tree_sha() {
    local repo=$1 commit=$2 tree
    tree=$(gh api "repos/$repo/git/commits/$commit" --jq .tree.sha) || return
    [[ $tree =~ ^[0-9a-f]{40}$ ]] || return 1
    gh api "repos/$repo/git/trees/$tree?recursive=1" |
        jq -er 'if .truncated then error("Git tree truncated") else
            [.tree[] | select(.path == ".github/workflows" and .type == "tree") | .sha] |
            if length == 1 then .[0] else error("Cannot identify workflow tree") end end'
}

assert_publish_target() {
    local repo=$1 tag=$2 source_sha=$3 tag_sha main_sha source_tree main_tree
    [[ $source_sha =~ ^[0-9a-f]{40}$ ]] || return 1
    tag_sha=$(release_tag_sha "$repo" "$tag") || return
    if [[ -n $tag_sha ]]; then
        if [[ $tag_sha != "$source_sha" ]]; then
            echo "Release tag $tag already points to $tag_sha, expected $source_sha; refusing to alter it." >&2
            return 1
        fi
        printf 'Existing lightweight tag %s identifies %s.\n' "$tag" "$source_sha" >&2
        return 0
    fi
    main_sha=$(gh api "repos/$repo/git/ref/heads/main" --jq .object.sha) || return
    [[ $main_sha =~ ^[0-9a-f]{40}$ ]] || return 1
    if [[ $source_sha == "$main_sha" ]]; then
        echo "Publish preflight: source is current main HEAD ($source_sha)." >&2
        return 0
    fi
    source_tree=$(workflow_tree_sha "$repo" "$source_sha") || return
    main_tree=$(workflow_tree_sha "$repo" "$main_sha") || return
    if [[ $source_tree != "$main_tree" ]]; then
        echo "Publish blocked: .github/workflows differs between build $source_sha and main $main_sha." >&2
        echo "GITHUB_TOKEN cannot create a tag for this workflow tree. Leave workflow files unchanged during builds; use the documented exact-tag recovery." >&2
        return 1
    fi
    echo "Publish preflight: main advanced, but .github/workflows is identical ($source_tree)." >&2
}

ensure_verified_tag() {
    local repo=$1 tag=$2 source_sha=$3 tag_sha created
    # Called only by the publish job, AFTER artifact checksum and QA checks.
    assert_publish_target "$repo" "$tag" "$source_sha" || return
    tag_sha=$(release_tag_sha "$repo" "$tag") || return
    if [[ -z $tag_sha ]]; then
        echo "Creating exact source tag $tag at $source_sha (not a release yet)." >&2
        created=$(gh api --method POST "repos/$repo/git/refs" \
            -f "ref=refs/tags/$tag" -f "sha=$source_sha" --jq .object.sha) || {
            echo "Tag creation failed; no draft release was created." >&2
            return 1
        }
        [[ $created == "$source_sha" ]] || return 1
    fi
    tag_sha=$(release_tag_sha "$repo" "$tag") || return
    [[ $tag_sha == "$source_sha" ]] || {
        echo "Tag verification failed; refusing release publication." >&2
        return 1
    }
}
