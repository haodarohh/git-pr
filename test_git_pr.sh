#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
REAL_GIT=$(command -v git)
TMP_ROOT=$(mktemp -d)
trap 'rm -rf "$TMP_ROOT"' EXIT

pass_count=0
fail_count=0
last_status=0
last_stdout=""
last_stderr=""

record_pass() { pass_count=$((pass_count + 1)); printf 'ok - %s\n' "$1"; }
record_fail() {
    fail_count=$((fail_count + 1))
    printf 'not ok - %s\n  status: %s\n  stdout: %s\n  stderr: %s\n' "$1" "$last_status" "$last_stdout" "$last_stderr" >&2
}

assert_success_url() {
    local name=$1 expected_url=$2
    if [ "$last_status" -eq 0 ] && [ "$last_stdout" = "$expected_url" ] && [ -z "$last_stderr" ]; then
        record_pass "$name"
    else
        printf '  expected status 0, stdout %s, empty stderr\n' "$expected_url" >&2
        record_fail "$name"
    fi
}

assert_failure_contains() {
    local name=$1 needle=$2
    if [ "$last_status" -ne 0 ] && [ -z "$last_stdout" ] && [[ "$last_stderr" == *"$needle"* ]]; then
        record_pass "$name"
    else
        printf '  expected non-zero, empty stdout, stderr containing: %s\n' "$needle" >&2
        record_fail "$name"
    fi
}

make_fake_bin() {
    local dir=$1 include_git_url=${2:-yes}
    mkdir -p "$dir"
    if [ "$include_git_url" = "yes" ]; then
        cat >"$dir/git-url" <<'EOF_GIT_URL'
#!/usr/bin/env bash
set -euo pipefail
remote=${1:-}
if [ -z "$remote" ]; then
    printf 'remote required\n' >&2
    exit 1
fi
printf '%s\n' "${GIT_PR_BASE_URL:-https://github.com/OWNER/REPO}"
EOF_GIT_URL
        chmod +x "$dir/git-url"
    fi
}

make_repo() {
    local repo=$1 remote=$2
    mkdir -p "$repo"
    "$REAL_GIT" init --bare -q "$remote"
    "$REAL_GIT" -C "$repo" init -q
    "$REAL_GIT" -C "$repo" config user.name 'Test User'
    "$REAL_GIT" -C "$repo" config user.email 'test@example.com'
    printf 'one\n' >"$repo/file.txt"
    "$REAL_GIT" -C "$repo" add file.txt
    "$REAL_GIT" -C "$repo" commit -q -m 'initial'
    "$REAL_GIT" -C "$repo" checkout -q -b feature
    printf 'feature\n' >>"$repo/file.txt"
    "$REAL_GIT" -C "$repo" commit -q -am 'feature'
    "$REAL_GIT" -C "$repo" remote add origin "$remote"
    "$REAL_GIT" -C "$repo" push -q -u origin feature
    set_pr_refs "$remote" 123
}

remote_feature_sha() {
    "$REAL_GIT" --git-dir="$1" rev-parse refs/heads/feature
}

clear_pr_refs() {
    local remote=$1
    while read -r ref; do
        [ -n "$ref" ] && "$REAL_GIT" --git-dir="$remote" update-ref -d "$ref"
    done < <("$REAL_GIT" --git-dir="$remote" for-each-ref --format='%(refname)' refs/pull || true)
}

set_pr_refs() {
    local remote=$1
    shift
    local sha
    sha=$(remote_feature_sha "$remote")
    clear_pr_refs "$remote"
    for number in "$@"; do
        "$REAL_GIT" --git-dir="$remote" update-ref "refs/pull/$number/head" "$sha"
    done
}

set_no_matching_pr_ref() {
    local repo=$1 remote=$2
    clear_pr_refs "$remote"
    local old_sha
    old_sha=$("$REAL_GIT" -C "$repo" rev-list --max-parents=0 HEAD)
    "$REAL_GIT" --git-dir="$remote" update-ref refs/pull/789/head "$old_sha"
}

make_stale_local_branch() {
    local repo=$1 remote=$2
    local old_sha
    old_sha=$("$REAL_GIT" -C "$repo" rev-parse HEAD)
    printf 'remote-only\n' >>"$repo/file.txt"
    "$REAL_GIT" -C "$repo" commit -q -am 'remote tip'
    "$REAL_GIT" -C "$repo" push -q origin feature
    set_pr_refs "$remote" 123
    "$REAL_GIT" -C "$repo" reset -q --hard "$old_sha"
}

run_in_repo() {
    local repo=$1 fakebin=$2
    shift 2
    local out err status
    out=$(mktemp); err=$(mktemp)
    set +e
    (cd "$repo" && PATH="$fakebin:$PROJECT_DIR:/usr/bin:/bin" "$@" >"$out" 2>"$err")
    status=$?
    set -e
    last_status=$status
    last_stdout=$(cat "$out")
    last_stderr=$(cat "$err")
    rm -f "$out" "$err"
}

run_outside_repo() {
    local fakebin=$1 out err status
    out=$(mktemp); err=$(mktemp)
    set +e
    (cd "$TMP_ROOT" && PATH="$fakebin:$PROJECT_DIR:/usr/bin:/bin" git pr >"$out" 2>"$err")
    status=$?
    set -e
    last_status=$status
    last_stdout=$(cat "$out")
    last_stderr=$(cat "$err")
    rm -f "$out" "$err"
}

FAKEBIN="$TMP_ROOT/fakebin"
make_fake_bin "$FAKEBIN" yes
REPO="$TMP_ROOT/repo"
REMOTE="$TMP_ROOT/remote.git"
make_repo "$REPO" "$REMOTE"

run_in_repo "$REPO" "$FAKEBIN" git pr
assert_success_url 'successful lookup prints pure PR URL' 'https://github.com/OWNER/REPO/pull/123'

run_in_repo "$REPO" "$FAKEBIN" git pr HEAD
assert_failure_contains 'explicit SHA argument is rejected' 'no positional arguments are supported in v1'

mkdir -p "$REPO/nested/dir"
run_in_repo "$REPO/nested/dir" "$FAKEBIN" git pr
assert_success_url 'nested subdirectory execution works' 'https://github.com/OWNER/REPO/pull/123'

STALE_REPO="$TMP_ROOT/stale-repo"
STALE_REMOTE="$TMP_ROOT/stale-remote.git"
make_repo "$STALE_REPO" "$STALE_REMOTE"
make_stale_local_branch "$STALE_REPO" "$STALE_REMOTE"
run_in_repo "$STALE_REPO" "$FAKEBIN" git pr
assert_success_url 'stale local branch resolves using upstream tip' 'https://github.com/OWNER/REPO/pull/123'

NO_UPSTREAM_REPO="$TMP_ROOT/no-upstream"
NO_UPSTREAM_REMOTE="$TMP_ROOT/no-upstream.git"
make_repo "$NO_UPSTREAM_REPO" "$NO_UPSTREAM_REMOTE"
"$REAL_GIT" -C "$NO_UPSTREAM_REPO" config --unset branch.feature.remote
"$REAL_GIT" -C "$NO_UPSTREAM_REPO" config --unset branch.feature.merge
run_in_repo "$NO_UPSTREAM_REPO" "$FAKEBIN" git pr
assert_failure_contains 'no upstream fails clearly' 'no upstream configured for current branch: feature'

NO_MATCH_REPO="$TMP_ROOT/no-match"
NO_MATCH_REMOTE="$TMP_ROOT/no-match.git"
make_repo "$NO_MATCH_REPO" "$NO_MATCH_REMOTE"
set_no_matching_pr_ref "$NO_MATCH_REPO" "$NO_MATCH_REMOTE"
run_in_repo "$NO_MATCH_REPO" "$FAKEBIN" git pr
assert_failure_contains 'no matching PR fails clearly' 'no pull request found for upstream origin/feature'

AMBIG_REPO="$TMP_ROOT/ambig"
AMBIG_REMOTE="$TMP_ROOT/ambig.git"
make_repo "$AMBIG_REPO" "$AMBIG_REMOTE"
set_pr_refs "$AMBIG_REMOTE" 123 456
run_in_repo "$AMBIG_REPO" "$FAKEBIN" git pr
assert_failure_contains 'ambiguous matching PR refs fail clearly' 'ambiguous pull request refs for upstream origin/feature'

MISSING_REPO="$TMP_ROOT/missing"
MISSING_REMOTE="$TMP_ROOT/missing.git"
make_repo "$MISSING_REPO" "$MISSING_REMOTE"
"$REAL_GIT" --git-dir="$MISSING_REMOTE" update-ref -d refs/heads/feature
run_in_repo "$MISSING_REPO" "$FAKEBIN" git pr
assert_failure_contains 'missing upstream branch fails clearly' 'upstream branch not found on remote: origin refs/heads/feature'

GIT_PR_BASE_URL=https://gitlab.com/OWNER/REPO run_in_repo "$REPO" "$FAKEBIN" git pr
assert_failure_contains 'non-GitHub base URL is rejected' 'unsupported remote host for v1'

FAKEBIN_NO_URL="$TMP_ROOT/fakebin-no-url"
make_fake_bin "$FAKEBIN_NO_URL" no
run_in_repo "$REPO" "$FAKEBIN_NO_URL" git pr
assert_failure_contains 'missing git-url fails clearly' 'git-url is required but unavailable on PATH'

run_outside_repo "$FAKEBIN"
assert_failure_contains 'outside Git repo fails clearly' 'not inside a git worktree'

DETACHED_REPO="$TMP_ROOT/detached"
DETACHED_REMOTE="$TMP_ROOT/detached.git"
make_repo "$DETACHED_REPO" "$DETACHED_REMOTE"
"$REAL_GIT" -C "$DETACHED_REPO" checkout -q --detach HEAD
run_in_repo "$DETACHED_REPO" "$FAKEBIN" git pr
assert_failure_contains 'detached HEAD fails clearly' 'current HEAD is detached'

NETWORK_REPO="$TMP_ROOT/network"
NETWORK_REMOTE="$TMP_ROOT/network.git"
make_repo "$NETWORK_REPO" "$NETWORK_REMOTE"
"$REAL_GIT" -C "$NETWORK_REPO" remote set-url origin "$TMP_ROOT/does-not-exist.git"
run_in_repo "$NETWORK_REPO" "$FAKEBIN" git pr
assert_failure_contains 'remote lookup network/auth failure fails clearly' 'failed to read upstream branch from remote origin'

printf '\n%d passed, %d failed\n' "$pass_count" "$fail_count"
if [ "$fail_count" -ne 0 ]; then
    exit 1
fi
