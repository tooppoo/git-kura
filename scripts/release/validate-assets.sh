#!/usr/bin/env bash
# Validate the exact release contract; stdout from validate is the upload list.
set -euo pipefail

if [[ $# != 2 || ! $2 =~ ^v[0-9]+\.[0-9]+\.[0-9]+([+-][0-9A-Za-z.+-]+)?$ ]]; then
    echo "Usage: $0 {validate|verify} vVERSION" >&2
    exit 1
fi
mode=$1
tag=$2
version=${tag#v}

archives=()
for os in Linux Darwin Windows; do
    for arch in x86_64 arm64; do
        ext=tar.gz
        if [[ $os == Windows ]]; then ext=zip; fi
        archives+=("dist/git-kura_${tag}_${os}_${arch}.${ext}")
    done
done
tools_archive=".tools-dist/git-kura-tools_${version}.tar.gz"
tools_manifest=".tools-dist/git-kura-tools_${version}.json"
files=("${archives[@]}" dist/checksums.txt dist/checksums.txt.sigstore.json "$tools_archive" "$tools_manifest")
for archive in "${archives[@]}"; do
    files+=("$archive.sbom.json")
done

fail() { echo "$*" >&2; exit 1; }

case "$mode" in
    validate)
        for file in "${files[@]}"; do
            [[ -f $file && -s $file ]] || fail "Missing or empty release asset: $file"
        done
        for archive in "${archives[@]}"; do
            hash=$(sha256sum "$archive")
            hash=${hash%% *}
            grep -Fxq "$hash  ${archive##*/}" dist/checksums.txt ||
                fail "Missing or incorrect checksum: $archive"
            jq -e 'type == "object"' "$archive.sbom.json" >/dev/null
        done
        jq -e 'type == "object"' dist/checksums.txt.sigstore.json >/dev/null
        hash=$(sha256sum "$tools_archive")
        hash=${hash%% *}
        jq -e --arg version "$version" --arg name "${tools_archive##*/}" --arg hash "$hash" \
            '.version == $version and .archiveName == $name and .checksumAlgorithm == "sha256" and .archiveChecksum == $hash' \
            "$tools_manifest" >/dev/null
        printf '%s\n' "${files[@]}"
        ;;
    verify)
        # Read the REST release object from stdin. Reject missing, extra, empty or unuploaded assets.
        expected=$(printf '%s\n' "${files[@]##*/}" | LC_ALL=C sort)
        actual=$(jq -er '.assets | if type == "array" and all(.[]; .state == "uploaded" and .size > 0) then .[].name else error("invalid release assets") end' | LC_ALL=C sort)
        diff -u <(printf '%s\n' "$expected") <(printf '%s\n' "$actual")
        ;;
    *) fail "Unknown mode: $mode" ;;
esac
