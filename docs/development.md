# Development

This document describes how to build and test git-kura locally.

## Build

Build the `git-kura` binary into `./bin`:

```sh
just build
```

## Unit and integration tests

Run the Go unit and integration tests:

```sh
just test
```

Run the full quality gate used in CI (format check, vet, coverage, and vulnerability scan):

```sh
just check
```

## Walkthrough test

`just walkthrough` builds `./bin/git-kura`, puts it first on `PATH`, and runs the [reportage cases](../scripts/test/walkthrough/walkthrough.repor). Each case initializes its own temporary Git repository with synthetic fixtures. The suite runs alongside the Go tests.

On Linux or macOS, install Git, jq, and [mise](https://mise.jdx.dev/installing-mise.html), then run these commands from the repository root. The Dev Container supplies Git, jq, and the mise-managed tools.

```sh
mise trust
mise install
mise exec -- just walkthrough
```

The same command works as `just walkthrough` when the tools are already on `PATH`. [`mise.toml`](../mise.toml) pins reportage to 0.0.11, which uses a POSIX shell for case actions and has no native Windows runner. Windows developers can use the Dev Container or WSL.

Reportage writes `result.json` and the referenced action and assertion evidence under `.reportage/runs/<run-id>/`. The recipe prints the artifact path and the case counts, passes `--fail-on-no-cases` so an empty selection fails, checks the structured summary, and runs `reportage evidence verify` against the generated evidence bundle. The CI walkthrough job retains the run artifacts for seven days, including on assertion failure. The cases use synthetic files and Git identities, and CI uploads only the runner artifacts.

### Coverage of the former shell walkthrough

| Former shell step | Reportage case and assertions |
| --- | --- |
| 1–2. Version on `PATH` and repository setup | **The freshly built CLI is available through Git** checks `git kura --version` exits 0. The per-case setup commits the same five fixture files into each isolated repository. |
| 3. Open alpha and beta | **Multiple worktrees and seal ownership** checks both opens and path lookups, then independently verifies Git registration and refs, checked-out file content, and metadata JSON. |
| 4–5. Claim paths, report a conflict, and list claims | **Multiple worktrees and seal ownership** checks both successful claims, exit 6 and both conflict messages for beta's attempted claim, and all three original key/path rows. |
| 6–7. Test paths, then unclaim and reassign | **Multiple worktrees and seal ownership** checks the conflict exit and stdout token, success for an owned and an unclaimed file, alpha's unclaim, beta's new claim, and the remaining conflict on file2. It also verifies the resulting ownership directly in the store. |
| 8. Diagnose a healthy and a malformed seal store | **Seal doctor accepts a healthy store and rejects malformed JSON** checks exit 0, a nonzero exit with `seal-doctor-error`, and restoration of the healthy store. |
| 9. Open gamma, close it, and release its seal | **Close releases only the target key and permits a same-key reopen** checks gamma's open, lookup, claim, and pre-close state, then verifies successful close, removal of its directory, metadata, Git registration and ref, and release of its seal in both the CLI listing and the store. It also verifies that alpha, beta, and unrelated refs survive and that gamma can reopen without reviving its old seal. |

The additional cases verify [dry-run purity](commands.md#git-kura-open-key) and [two close failure stages](commands.md#git-kura-close-key). They compare independent observations before and after each operation, including preservation of uncommitted edits and of the original commit when branch removal fails after worktree removal.

## Agent configuration with enozunu

[`enozunu.kdl`](../enozunu.kdl) declares shared and project-local AI agent skills and root instruction files (`CLAUDE.md` and `AGENTS.md`), pinned by [`enozunu.lock.json`](../enozunu.lock.json) using enozunu 0.10.0.

```sh
just enozunu-validate
just enozunu-summon
just enozunu-check
```

Edit `enozunu.kdl` or files under `ai/skills/`, then run `just enozunu-summon` to regenerate `.claude/`, `.agents/`, `CLAUDE.md`, `AGENTS.md`, `enozunu.lock.json`, and `.enozunu/provenance.json`. Commit `enozunu.kdl`, `enozunu.lock.json`, `.enozunu/provenance.json`, `CLAUDE.md`, and `AGENTS.md`; `.agents/`, `.claude/`, and `.codex/` are ignored by Git.

## Change records with rellog

Release change records are stored under `.rellog/records/` and validated with rellog 0.2.0.

```sh
just rellog-validate
just release-ready v0.3.0
```

`just check` validates the record store with `rellog record validate`. Before tagging a release, prepare release notes and the release manifest with `rellog prepare` and confirm `rellog ready <tag>` passes.
