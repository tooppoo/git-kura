coverage_threshold := "90"

# clone 直後や go.mod を変更した後の初期セットアップ。tidy と build を一括で実行する
default: setup

# clone 直後や go.mod を変更した後に実行して、依存解決とバイナリ生成をまとめて行う
setup: tidy build

# 手元でコードを書いた後に gofmt で全ファイルを一括整形する
fmt:
    gofmt -w $(find . -name '*.go')

# CI でフォーマット差分があれば検出して失敗させる。手元では fmt を使う
fmt-check:
    #!/bin/sh
    diff=$(gofmt -d $(find . -name '*.go'))
    if [ -n "$diff" ]; then
        echo "$diff"
        exit 1
    fi

# go vet でコンパイルは通るが問題になりやすいコードパターンを静的解析する
vet:
    go vet ./...

# 全パッケージのユニットテストを実行する。実装変更後の動作確認に使う
test:
    go test ./...

# 全パッケージをテストしつつ、本体 CLI / internal packages のカバレッジが閾値（90%）を下回れば失敗させる
coverage:
    #!/bin/sh
    # scripts/release is maintainer-facing release machinery, not runtime behavior of the distributed git-kura CLI.
    # Keep testing it via ./..., but exclude it from the coverage gate denominator; see docs/adr/20260629T085414Z_exclude-release-scripts-from-coverage-gate.md.
    coverpkg=$(go list ./... | grep -v '/scripts/release' | paste -sd, -)
    go test -covermode=atomic -coverpkg="$coverpkg" -coverprofile=coverage.out ./...
    go tool cover -func="{{justfile_directory()}}/coverage.out"
    go tool cover -func="{{justfile_directory()}}/coverage.out" | awk -v threshold="{{coverage_threshold}}" '/^total:/ { coverage=$3; sub(/%/, "", coverage); if (coverage + 0 < threshold + 0) { printf("coverage %.1f%% is below %.1f%%\n", coverage, threshold); exit 1 } printf("coverage %.1f%% meets %.1f%% threshold\n", coverage, threshold) }'

# 依存パッケージに既知の脆弱性がないかスキャンする。リリース前やセキュリティレビュー時に実行する
vuln:
    go tool govulncheck ./...

# go.mod と go.sum を整理する。依存を追加・削除した後や clone 直後に実行する
tidy:
    go mod tidy

# バイナリを ./bin/git-kura にビルドする。動作確認や手元での試用に使う
build:
    go build -o ./bin/git-kura ./cmd/git-kura

# バイナリをビルドしてから reportage で主要フローの E2E シナリオを実行する
walkthrough: build
    #!/bin/sh
    set -eu

    export PATH="{{justfile_directory()}}/bin:$PATH"
    # Each case initializes its own repository, even if just was invoked from a Git hook.
    git_env_vars=$(git rev-parse --local-env-vars)
    unset $git_env_vars
    export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null

    status=0
    result=$(reportage --fail-on-no-cases --format=json) || status=$?
    if [ -n "$result" ]; then
        printf '%s\n' "$result" | jq '{status, artifactRoot, summary, diagnostics, failedCases: [.tests[] | select(.status != "passed") | .name]}'
    fi
    if [ "$status" -ne 0 ]; then
        exit "$status"
    fi
    if ! printf '%s\n' "$result" | jq -e '.status == "passed" and .summary.passed > 0 and .summary.actions > 0 and .summary.assertions > 0' >/dev/null; then
        echo "Walkthrough did not execute any cases with actions and assertions successfully." >&2
        exit 1
    fi
    artifact_root=$(printf '%s\n' "$result" | jq -r '.artifactRoot // empty')
    if [ -n "$artifact_root" ]; then
        reportage evidence verify "$artifact_root" --format human
    fi

# 依存パッケージのライセンスが許可リスト内に収まっているか確認する。新しい依存を追加したときに実行する
license-check:
    go tool go-licenses check --include_tests ./...

# サードパーティライセンス情報を third_party_licenses/ に書き出す。リリース成果物に同梱するために実行する
license-save:
    go tool go-licenses save ./cmd/git-kura --save_path third_party_licenses

# 指定バージョンのツールアーカイブを .tools-dist/ に生成する。リリース時に GitHub Actions から呼ばれる
tools-archive version:
    sh scripts/build-tools-archive.sh {{version}} .tools-dist

# golangci-lint でスタイルや品質ルールを検査する。PR 提出前や check の一部として実行する
lint:
    golangci-lint run

# enozunu で AI エージェント設定のマニフェストを検証する
enozunu-validate:
    enozunu validate

# enozunu でロック解決と AI エージェント向けスキル・インストラクション生成を実行する
enozunu-summon:
    enozunu summon

# enozunu のロックファイルおよび生成済みルートインストラクションの整合性を確認する
enozunu-check:
    enozunu validate
    enozunu summon --frozen
    git diff --exit-code -- CLAUDE.md AGENTS.md enozunu.lock.json

# rellog の変更レコードおよびリレーションを検証する
rellog-validate:
    rellog record validate

# 指定リリース ID の rellog 準備状態を検証する
release-ready version:
    rellog ready "{{version}}"

# CI パイプラインで実行するチェック群（フォーマット・vet・カバレッジ・脆弱性・ライセンス）をまとめて走らせる
ci: fmt-check vet coverage vuln license-check

# lint を加えたフルチェック。PR マージ前のローカル最終確認や pre-push フックとして使う
check: lint ci rellog-validate

# リリーススクリプトを実行する。引数にサブコマンドを渡して plan / validate / tag などのステップを制御する
release +subs:
    go run scripts/release/main.go {{subs}}
