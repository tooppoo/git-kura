# Release Operations

This document describes the maintainer-facing release workflow, which is triggered by pushing a version tag (`v*`). Homebrew and Scoop updates run separately in their package-manager repositories.

## Release workflow

Create the release tag from the intended, reviewed commit after preparing the release with `rellog prepare <tag> --notes <file> --run` and verifying `rellog ready <tag>`. Push the tag without rewriting an existing tag. The tag workflow verifies release readiness with `rellog ready`, runs `just ci`, saves licenses, builds the release assets with GoReleaser (`release --skip=publish`), validates the complete 16-file asset set, and uploads the prepared `.rellog/release-notes/<tag>.md` body and validated assets via `softprops/action-gh-release`. It then queries the published release and verifies that every expected asset is uploaded and nonempty, with no unexpected assets.

For details of the required files, see [Release Assets](release-assets.md). To validate generated local files without publishing, run:

```sh
bash scripts/release/validate-assets.sh validate v0.2.1
```

The regression tests can be run with `bash scripts/test/test-release-assets.sh` and also run in PR CI. The validator requires Bash, jq and sha256sum (available on the Ubuntu runner).

## Scoop bucket update

git-kura's release script no longer updates the Scoop bucket manifest. The responsibility for updating `bucket/git-kura.json` in the `catalog-scoop-bucket` repository — computing the fixed version, `browser_download_url`, and sha256 checksum, creating the update branch, and opening the pull request — now lives in that repository's own workflow. git-kura does not know about the bucket manifest JSON structure, the bucket repository's branches, or its PR-creation flow.

After the release workflow has published the GitHub Release assets, run the `catalog-scoop-bucket` repository's manifest update workflow to produce the bucket update PR. See the bucket repository for its own operating instructions:

- <https://github.com/tooppoo/catalog-scoop-bucket>

## Homebrew tap update

git-kura's release script no longer updates the Homebrew formula. The responsibility for updating `Formula/git-kura.rb` in the `homebrew-tap-catalog` repository — computing the fixed version, macOS archive `browser_download_url` values, sha256 checksums, branch, validation, and pull request flow — now lives in that repository's own workflow. git-kura does not know about the tap formula structure, the tap repository's branches, or its PR-creation flow.

After the release workflow has published the GitHub Release assets, run the `homebrew-tap-catalog` repository's formula update workflow to produce the tap update PR. See the tap repository for its own operating instructions:

- <https://github.com/tooppoo/homebrew-tap-catalog>

## Failure inspection

Inspect the Release workflow logs and the GitHub Release asset list. A successful GoReleaser step alone does not prove that the files were uploaded. If validation or post-publication verification fails, investigate the missing or invalid files before distributing the release to package managers. Do not force-push an existing release tag; recover against the original tagged commit or publish a corrected version.
