# verification.md

## Verification Verdict

PASS

## Commands Run

```sh
bash -n git-pr
bash -n test_git_pr.sh
./test_git_pr.sh
PATH=/home/mrg/git-pr:$PATH git pr
git ls-remote origin refs/heads/test/branch-1
upstream_sha=$(git ls-remote origin refs/heads/test/branch-1 | awk '{print $1}')
git ls-remote origin 'refs/pull/*/head' | awk -v sha="$upstream_sha" '$1 == sha {print}'
git url origin
git diff --check -- README.md spec.md problems.md design.md checkpoints.md review.md verification.md git-pr test_git_pr.sh
if command -v shellcheck >/dev/null 2>&1; then shellcheck git-pr test_git_pr.sh; else echo 'shellcheck not installed; skipped'; fi
git status --short --branch
```

## Evidence

- `bash -n git-pr`: pass.
- `bash -n test_git_pr.sh`: pass.
- `./test_git_pr.sh`: pass.

Deterministic test output summary:

```text
13 passed, 0 failed
```

Covered deterministic test cases:

- successful lookup prints pure PR URL
- explicit SHA argument is rejected
- nested subdirectory execution works
- stale local branch resolves using upstream tip
- no upstream fails clearly
- no matching PR fails clearly
- ambiguous matching PR refs fail clearly
- missing upstream branch fails clearly
- non-GitHub base URL is rejected
- missing `git-url` fails clearly
- outside Git repo fails clearly
- detached HEAD fails clearly
- remote lookup network/auth failure fails clearly

## Live GitHub PR Smoke Evidence

The user created a real PR, so live validation was rerun against the current repository.

Repository state:

```text
branch: test/branch-1
upstream: origin/test/branch-1
origin: git@github.com:haodarohh/git-pr.git
```

Live command:

```sh
PATH=/home/mrg/git-pr:$PATH git pr
```

Output:

```text
https://github.com/haodarohh/git-pr/pull/1
```

Supporting remote-ref evidence:

```text
git ls-remote origin refs/heads/test/branch-1
6aa3b4f9b3eb55ff9362098f49fb92f924578c60	refs/heads/test/branch-1

git ls-remote origin 'refs/pull/*/head' | awk -v sha="$upstream_sha" '$1 == sha {print}'
6aa3b4f9b3eb55ff9362098f49fb92f924578c60	refs/pull/1/head

git url origin
https://github.com/haodarohh/git-pr
```

This verifies the approved live behavior:

```text
configured upstream tip SHA -> refs/pull/1/head -> git-url base URL -> https://github.com/haodarohh/git-pr/pull/1
```

Additional checks:

- `git diff --check`: pass.
- `shellcheck`: skipped because not installed.
- repo status: expected untracked implementation/design/review artifacts; no commit made in this rerun.

## Checkpoint Mapping

- `git pr` recognized as Git subcommand: pass via deterministic tests and live `git pr` invocation.
- successful PR URL lookup from configured upstream: pass via live PR #1 and deterministic tests.
- local stale branch uses upstream tip: pass via deterministic test.
- no upstream fails clearly: pass.
- explicit SHA/branch arguments rejected: pass.
- no matching PR fails clearly: pass.
- ambiguous matching PR refs fail clearly: pass.
- missing upstream branch fails clearly: pass.
- non-GitHub base URL rejected: pass.
- missing `git-url` fails clearly: pass.
- nested subdirectory execution works: pass.
- outside Git repo fails clearly: pass.
- detached HEAD fails clearly: pass.
- required local tools: pass for `git` and `git-url`; `shellcheck` absent but optional.
- GitHub remote refs visible or mocked: pass via live GitHub PR refs and deterministic local bare remote refs.
- `gh` not required: pass; validation did not use `gh`.
- `git-url` remains URL normalization source: pass by implementation inspection, fake `git-url` tests, and live `git url origin` evidence.
- command is read-only: pass by implementation inspection and validation behavior.
- no global Git config or dotfiles changes during implementation: pass for this rerun; dotfiles had pre-existing unrelated local modifications outside this task.

## Notes / Blockers

No blockers.
