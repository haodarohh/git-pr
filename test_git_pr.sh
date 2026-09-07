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
    if [ "$last_status" -ne 0 ] && [[ "$last_stderr" == *"$needle"* ]]; then
        record_pass "$name"
    else
        printf '  expected non-zero, stderr containing: %s\n' "$needle" >&2
        record_fail "$name"
    fi
}

assert_failure_with_stdout() {
    local name=$1 expected_stdout=$2 needle_stderr=$3
    if [ "$last_status" -ne 0 ] && [ "$last_stdout" = "$expected_stdout" ] && [[ "$last_stderr" == *"$needle_stderr"* ]]; then
        record_pass "$name"
    else
        printf '  expected non-zero, stdout: %s, stderr containing: %s\n' "$expected_stdout" "$needle_stderr" >&2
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
remote=${1:-origin}
case "$remote" in
    origin) printf '%s\n' "${GIT_PR_ORIGIN_BASE_URL:-https://github.com/OWNER/REPO}" ;;
    gitlab) printf '%s\n' "${GIT_PR_GITLAB_BASE_URL:-https://this_is_my_own_special.rule:10443/OWNER/REPO}" ;;
    *) printf '%s\n' "${GIT_PR_BASE_URL:-https://example.com/OWNER/REPO}" ;;
esac
EOF_GIT_URL
        chmod +x "$dir/git-url"
    fi
}

make_repo() {
    local repo=$1 remote=$2 remote_name=${3:-origin}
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
    "$REAL_GIT" -C "$repo" remote add "$remote_name" "$remote"
    "$REAL_GIT" -C "$repo" push -q -u "$remote_name" feature
}

remote_feature_sha() {
    "$REAL_GIT" --git-dir="$1" rev-parse refs/heads/feature
}

clear_request_refs() {
    local remote=$1 namespace=$2
    while read -r ref; do
        [ -n "$ref" ] && "$REAL_GIT" --git-dir="$remote" update-ref -d "$ref"
    done < <("$REAL_GIT" --git-dir="$remote" for-each-ref --format='%(refname)' "$namespace" || true)
}

set_github_pr_refs() {
    local remote=$1
    shift
    local sha
    sha=$(remote_feature_sha "$remote")
    clear_request_refs "$remote" refs/pull
    for number in "$@"; do
        "$REAL_GIT" --git-dir="$remote" update-ref "refs/pull/$number/head" "$sha"
    done
}

set_gitlab_mr_refs() {
    local remote=$1
    shift
    local sha
    sha=$(remote_feature_sha "$remote")
    clear_request_refs "$remote" refs/merge-requests
    for number in "$@"; do
        "$REAL_GIT" --git-dir="$remote" update-ref "refs/merge-requests/$number/head" "$sha"
    done
}

set_no_matching_request_ref() {
    local repo=$1 remote=$2 namespace=$3 number=$4
    clear_request_refs "$remote" "$namespace"
    local old_sha
    old_sha=$("$REAL_GIT" -C "$repo" rev-list --max-parents=0 HEAD)
    case "$namespace" in
        refs/pull) "$REAL_GIT" --git-dir="$remote" update-ref "refs/pull/$number/head" "$old_sha" ;;
        refs/merge-requests) "$REAL_GIT" --git-dir="$remote" update-ref "refs/merge-requests/$number/head" "$old_sha" ;;
    esac
}

make_stale_local_branch() {
    local repo=$1 remote=$2 remote_name=${3:-origin}
    local old_sha
    old_sha=$("$REAL_GIT" -C "$repo" rev-parse HEAD)
    printf 'remote-only\n' >>"$repo/file.txt"
    "$REAL_GIT" -C "$repo" commit -q -am 'remote tip'
    "$REAL_GIT" -C "$repo" push -q "$remote_name" feature
    set_github_pr_refs "$remote" 123
    "$REAL_GIT" -C "$repo" reset -q --hard "$old_sha"
}

make_dual_remote_repo() {
    local repo=$1 origin_remote=$2 gitlab_remote=$3
    make_repo "$repo" "$origin_remote" origin
    "$REAL_GIT" init --bare -q "$gitlab_remote"
    "$REAL_GIT" -C "$repo" remote add gitlab "$gitlab_remote"
    "$REAL_GIT" -C "$repo" push -q gitlab feature
    set_github_pr_refs "$origin_remote" 123
    set_gitlab_mr_refs "$gitlab_remote" 456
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
make_repo "$REPO" "$REMOTE" origin
set_github_pr_refs "$REMOTE" 123

run_in_repo "$REPO" "$FAKEBIN" git pr
assert_success_url 'default origin GitHub lookup prints pure PR URL' 'https://github.com/OWNER/REPO/pull/123'

run_in_repo "$REPO" "$FAKEBIN" git pr 999
assert_success_url 'numeric arg assembles GitHub PR URL directly' 'https://github.com/OWNER/REPO/pull/999'

run_in_repo "$REPO" "$FAKEBIN" git pr 1 2
assert_failure_contains 'two pr-numbers are rejected' 'only one pr-number can be specified'

run_in_repo "$REPO" "$FAKEBIN" git pr --remote origin
assert_failure_contains '--remote option is rejected' 'unsupported option: --remote'

run_in_repo "$REPO" "$FAKEBIN" git pr -r origin
assert_failure_contains '-r option is rejected' 'unsupported option: -r'

run_in_repo "$REPO" "$FAKEBIN" git pr HEAD extra
assert_failure_contains 'multiple remote arguments are rejected' 'only one remote can be specified'
run_in_repo "$REPO" "$FAKEBIN" git pr --remote=origin
assert_failure_contains '--remote=<remote> option is rejected' 'unsupported option: --remote=origin'

mkdir -p "$REPO/nested/dir"
run_in_repo "$REPO/nested/dir" "$FAKEBIN" git pr
assert_success_url 'nested subdirectory execution works' 'https://github.com/OWNER/REPO/pull/123'

DUAL_REPO="$TMP_ROOT/dual-repo"
DUAL_ORIGIN="$TMP_ROOT/dual-origin.git"
DUAL_GITLAB="$TMP_ROOT/dual-gitlab.git"
make_dual_remote_repo "$DUAL_REPO" "$DUAL_ORIGIN" "$DUAL_GITLAB"
run_in_repo "$DUAL_REPO" "$FAKEBIN" git pr
assert_success_url 'default remote is origin even when gitlab remote exists' 'https://github.com/OWNER/REPO/pull/123'
run_in_repo "$DUAL_REPO" "$FAKEBIN" git pr gitlab
assert_success_url 'positional gitlab remote returns mapped GitLab MR URL' 'https://this_is_my_own_special.rule:10443/OWNER/REPO/-/merge_requests/456'
run_in_repo "$DUAL_REPO" "$FAKEBIN" git pr gitlab 789
assert_success_url 'remote + numeric arg assembles GitLab MR URL directly' 'https://this_is_my_own_special.rule:10443/OWNER/REPO/-/merge_requests/789'
run_in_repo "$DUAL_REPO" "$FAKEBIN" git pr 42 gitlab
assert_success_url 'numeric + remote (order-independent) assembles MR URL' 'https://this_is_my_own_special.rule:10443/OWNER/REPO/-/merge_requests/42'
"$REAL_GIT" -C "$DUAL_REPO" remote add gitlab-other "$DUAL_ORIGIN"
run_in_repo "$DUAL_REPO" "$FAKEBIN" git pr gitlab-other
assert_failure_contains 'remote name gitlab does not override unsupported base URL' 'unsupported remote host for v1'

STALE_REPO="$TMP_ROOT/stale-repo"
STALE_REMOTE="$TMP_ROOT/stale-remote.git"
make_repo "$STALE_REPO" "$STALE_REMOTE" origin
make_stale_local_branch "$STALE_REPO" "$STALE_REMOTE" origin
run_in_repo "$STALE_REPO" "$FAKEBIN" git pr
assert_success_url 'stale local branch resolves using remote branch tip' 'https://github.com/OWNER/REPO/pull/123'

NO_REMOTE_REPO="$TMP_ROOT/no-remote"
NO_REMOTE_REMOTE="$TMP_ROOT/no-remote.git"
make_repo "$NO_REMOTE_REPO" "$NO_REMOTE_REMOTE" origin
run_in_repo "$NO_REMOTE_REPO" "$FAKEBIN" git pr gitlab
assert_failure_contains 'missing selected remote fails clearly' 'no such remote: gitlab'

NO_MATCH_REPO="$TMP_ROOT/no-match"
NO_MATCH_REMOTE="$TMP_ROOT/no-match.git"
make_repo "$NO_MATCH_REPO" "$NO_MATCH_REMOTE" origin
set_no_matching_request_ref "$NO_MATCH_REPO" "$NO_MATCH_REMOTE" refs/pull 789
run_in_repo "$NO_MATCH_REPO" "$FAKEBIN" git pr
assert_failure_with_stdout 'no matching PR outputs create PR URL on stdout and error on stderr' 'https://github.com/OWNER/REPO/compare/master...feature?expand=1' 'no pull request found for origin/feature'

NO_MATCH_GITLAB_REPO="$TMP_ROOT/no-match-gitlab"
NO_MATCH_GITLAB_ORIGIN="$TMP_ROOT/no-match-gitlab-origin.git"
NO_MATCH_GITLAB_REMOTE="$TMP_ROOT/no-match-gitlab.git"
make_dual_remote_repo "$NO_MATCH_GITLAB_REPO" "$NO_MATCH_GITLAB_ORIGIN" "$NO_MATCH_GITLAB_REMOTE"
set_no_matching_request_ref "$NO_MATCH_GITLAB_REPO" "$NO_MATCH_GITLAB_REMOTE" refs/merge-requests 789
run_in_repo "$NO_MATCH_GITLAB_REPO" "$FAKEBIN" git pr gitlab
assert_failure_with_stdout 'no matching GitLab MR outputs create MR URL on stdout and error on stderr' 'https://this_is_my_own_special.rule:10443/OWNER/REPO/-/merge_requests/new?merge_request[source_branch]=feature&merge_request[target_branch]=master' 'no merge request found for gitlab/feature'

AMBIG_REPO="$TMP_ROOT/ambig"
AMBIG_REMOTE="$TMP_ROOT/ambig.git"
make_repo "$AMBIG_REPO" "$AMBIG_REMOTE" origin
set_github_pr_refs "$AMBIG_REMOTE" 123 456
run_in_repo "$AMBIG_REPO" "$FAKEBIN" git pr
assert_failure_contains 'ambiguous matching PR refs fail clearly' 'ambiguous pull request refs for origin/feature'

AMBIG_GITLAB_REPO="$TMP_ROOT/ambig-gitlab"
AMBIG_GITLAB_ORIGIN="$TMP_ROOT/ambig-gitlab-origin.git"
AMBIG_GITLAB_REMOTE="$TMP_ROOT/ambig-gitlab.git"
make_dual_remote_repo "$AMBIG_GITLAB_REPO" "$AMBIG_GITLAB_ORIGIN" "$AMBIG_GITLAB_REMOTE"
set_gitlab_mr_refs "$AMBIG_GITLAB_REMOTE" 456 789
run_in_repo "$AMBIG_GITLAB_REPO" "$FAKEBIN" git pr gitlab
assert_failure_contains 'ambiguous matching GitLab MR refs fail clearly' 'ambiguous merge request refs for gitlab/feature'

MISSING_REPO="$TMP_ROOT/missing"
MISSING_REMOTE="$TMP_ROOT/missing.git"
make_repo "$MISSING_REPO" "$MISSING_REMOTE" origin
"$REAL_GIT" --git-dir="$MISSING_REMOTE" update-ref -d refs/heads/feature
run_in_repo "$MISSING_REPO" "$FAKEBIN" git pr
assert_failure_contains 'missing remote branch fails clearly' 'remote branch not found: origin refs/heads/feature'

FAKEBIN_NO_URL="$TMP_ROOT/fakebin-no-url"
make_fake_bin "$FAKEBIN_NO_URL" no
run_in_repo "$REPO" "$FAKEBIN_NO_URL" git pr
assert_failure_contains 'missing git-url fails clearly' 'git-url is required but unavailable on PATH'

run_outside_repo "$FAKEBIN"
assert_failure_contains 'outside Git repo fails clearly' 'not inside a git worktree'

DETACHED_REPO="$TMP_ROOT/detached"
DETACHED_REMOTE="$TMP_ROOT/detached.git"
make_repo "$DETACHED_REPO" "$DETACHED_REMOTE" origin
"$REAL_GIT" -C "$DETACHED_REPO" checkout -q --detach HEAD
run_in_repo "$DETACHED_REPO" "$FAKEBIN" git pr
assert_failure_contains 'detached HEAD fails clearly' 'current HEAD is detached'
run_in_repo "$DETACHED_REPO" "$FAKEBIN" git pr 7
assert_success_url 'detached HEAD with pr-number bypasses branch check' 'https://github.com/OWNER/REPO/pull/7'

NETWORK_REPO="$TMP_ROOT/network"
NETWORK_REMOTE="$TMP_ROOT/network.git"
make_repo "$NETWORK_REPO" "$NETWORK_REMOTE" origin
"$REAL_GIT" -C "$NETWORK_REPO" remote set-url origin "$TMP_ROOT/does-not-exist.git"
run_in_repo "$NETWORK_REPO" "$FAKEBIN" git pr
assert_failure_contains 'remote lookup network/auth failure fails clearly' 'failed to read github refs from remote origin'

# -c / --create tests
run_in_repo "$REPO" "$FAKEBIN" git pr -c
assert_success_url '-c flag generates GitHub create PR URL' 'https://github.com/OWNER/REPO/compare/master...feature?expand=1'

run_in_repo "$REPO" "$FAKEBIN" git pr --create
assert_success_url '--create flag generates GitHub create PR URL' 'https://github.com/OWNER/REPO/compare/master...feature?expand=1'

run_in_repo "$DUAL_REPO" "$FAKEBIN" git pr -c gitlab
assert_success_url '-c with gitlab remote generates GitLab create MR URL' 'https://this_is_my_own_special.rule:10443/OWNER/REPO/-/merge_requests/new?merge_request[source_branch]=feature&merge_request[target_branch]=master'

run_in_repo "$REPO" "$FAKEBIN" git pr -c 123
assert_failure_contains '-c with pr-number is rejected' '-c incompatible with pr-number'

printf '\n%d passed, %d failed\n' "$pass_count" "$fail_count"
if [ "$fail_count" -ne 0 ]; then
    exit 1
fi
