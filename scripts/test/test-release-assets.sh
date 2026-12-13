#!/usr/bin/env bash
set -euo pipefail
validator="$(cd "$(dirname "$0")/.." && pwd)/release/validate-assets.sh"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
mkdir dist .tools-dist
tag=v1.2.3
for os in Linux Darwin Windows; do
    for arch in x86_64 arm64; do
        ext=tar.gz
        if [[ $os == Windows ]]; then ext=zip; fi
        name="git-kura_${tag}_${os}_${arch}.${ext}"
        printf 'fixture\n' > "dist/$name"
        printf '{}\n' > "dist/$name.sbom.json"
        (cd dist && sha256sum "$name") >> dist/checksums.txt
    done
done
printf '{}\n' > dist/checksums.txt.sigstore.json
printf 'tools\n' > .tools-dist/git-kura-tools_1.2.3.tar.gz
hash=$(sha256sum .tools-dist/git-kura-tools_1.2.3.tar.gz)
jq -n --arg hash "${hash%% *}" '{"version":"1.2.3","archiveName":"git-kura-tools_1.2.3.tar.gz","checksumAlgorithm":"sha256","archiveChecksum":$hash}' > .tools-dist/git-kura-tools_1.2.3.json
printf 'not for release\n' > dist/metadata.json

files=$(bash "$validator" validate "$tag")
[[ $(printf '%s\n' "$files" | wc -l) -eq 16 ]]
if grep -q metadata.json <<< "$files"; then
    echo "Unexpected local metadata in upload list" >&2
    exit 1
fi
assets=$(printf '%s\n' "$files" | jq -Rn '[inputs | split("/") | last | {name: ., size: 1, state: "uploaded"}] | {assets: .}')
bash "$validator" verify "$tag" <<< "$assets"

expect_failure() {
    if "$@" >/dev/null 2>&1; then
        echo "Expected failure: $*" >&2
        exit 1
    fi
}
for file in dist/git-kura_v1.2.3_Linux_x86_64.tar.gz dist/git-kura_v1.2.3_Windows_arm64.zip.sbom.json dist/checksums.txt dist/checksums.txt.sigstore.json .tools-dist/git-kura-tools_1.2.3.tar.gz .tools-dist/git-kura-tools_1.2.3.json; do
    mv "$file" "$file.saved"
    expect_failure bash "$validator" validate "$tag"
    touch "$file"
    expect_failure bash "$validator" validate "$tag"
    mv "$file.saved" "$file"
done
printf 'corrupt\n' >> dist/git-kura_v1.2.3_Linux_x86_64.tar.gz
expect_failure bash "$validator" validate "$tag"
expect_failure bash "$validator" verify "$tag" <<< '{"assets":[]}'
expect_failure bash "$validator" verify "$tag" <<< "$(jq 'del(.assets[0])' <<< "$assets")"
expect_failure bash "$validator" verify "$tag" <<< "$(jq '.assets[0].size = 0' <<< "$assets")"
expect_failure bash "$validator" verify "$tag" <<< "$(jq '.assets[0].state = "starter"' <<< "$assets")"
expect_failure bash "$validator" verify "$tag" <<< "$(jq '.assets += [{name:"unexpected",size:1,state:"uploaded"}]' <<< "$assets")"
echo "Release asset regression tests passed."
