# checkpoints.md

## Acceptance Checkpoints

- [ ] Checkpoint: `git pr` is recognized as a Git subcommand.
  - Source requirement: executable named `git-pr` on `PATH` should be invokable as `git pr`.
  - Verification method: put implementation on a test `PATH`; run `git pr` from a fixture repo.
  - Expected evidence: Git dispatches to the project command rather than reporting an unknown subcommand.

- [ ] Checkpoint: successful PR URL lookup from configured upstream.
  - Source requirement: current branch's configured upstream remote branch tip SHA maps to a GitHub `refs/pull/*/head` ref.
  - Verification method: fixture repo or mocked remote output where upstream tip equals exactly one known PR head SHA.
  - Expected evidence: exit code `0`; stdout is exactly `https://github.com/OWNER/REPO/pull/NUMBER`; stderr is empty or non-essential diagnostics-free.

- [ ] Checkpoint: local stale branch still resolves using upstream tip.
  - Source requirement: use remote/upstream branch tip, not local `HEAD`.
  - Verification method: fixture where local `HEAD` differs from upstream branch tip, but upstream tip matches a PR head ref.
  - Expected evidence: command returns the PR for the upstream tip, not a result based on local `HEAD`.

- [ ] Checkpoint: no upstream fails clearly.
  - Source requirement: no fallback guessing such as `origin/<current-branch>`.
  - Verification method: run in a branch without configured upstream, even if an `origin/<current-branch>` ref exists.
  - Expected evidence: non-zero exit; stderr says no upstream is configured; stdout is empty.

- [ ] Checkpoint: explicit SHA/branch arguments are rejected in v1.
  - Source requirement: v1 should not accept/copy explicit SHA input.
  - Verification method: run `git pr HEAD`, `git pr <sha>`, or `git pr some-branch`.
  - Expected evidence: non-zero exit; stderr explains usage/no positional arguments; stdout is empty.

- [ ] Checkpoint: no matching PR fails clearly.
  - Source requirement: missing PR should not emit a bogus URL.
  - Verification method: fixture where upstream tip has no matching `refs/pull/*/head` ref.
  - Expected evidence: non-zero exit; stderr says no PR was found; stdout is empty.

- [ ] Checkpoint: ambiguous matching PR refs fail clearly.
  - Source requirement: multiple matching PR refs should not be silently resolved.
  - Verification method: mocked `git ls-remote` output with two `refs/pull/*/head` refs for the same SHA.
  - Expected evidence: non-zero exit; stderr identifies ambiguity and PR numbers; stdout is empty.

- [ ] Checkpoint: missing upstream branch fails clearly.
  - Source requirement: upstream remote branch tip must be resolvable from the remote.
  - Verification method: fixture branch has upstream config, but `git ls-remote <remote> <merge-ref>` returns no row.
  - Expected evidence: non-zero exit; stderr says upstream branch was not found; stdout is empty.

- [ ] Checkpoint: non-GitHub base URL is rejected for v1.
  - Source requirement: initial version supports GitHub only.
  - Verification method: fake or fixture `git-url` returns a non-`https://github.com/...` URL.
  - Expected evidence: non-zero exit; stderr says unsupported remote host; stdout is empty.

- [ ] Checkpoint: missing `git-url` fails clearly.
  - Source requirement: URL normalization is delegated to `git-url`.
  - Verification method: run with a controlled `PATH` where `git-url`/`git url` is unavailable or returns non-zero.
  - Expected evidence: non-zero exit; stderr says `git-url` is required/unavailable; stdout is empty.

- [ ] Checkpoint: nested subdirectory execution works.
  - Source requirement: command works from subdirectories inside a Git worktree.
  - Verification method: run from a nested directory in a fixture repo.
  - Expected evidence: same PR URL/result as repository root.

- [ ] Checkpoint: outside Git repo fails clearly.
  - Source requirement: command requires a Git worktree.
  - Verification method: run from a temporary directory that is not a Git repository.
  - Expected evidence: non-zero exit; stderr identifies not being inside a Git worktree; stdout is empty.

- [ ] Checkpoint: detached HEAD fails clearly.
  - Source requirement: command needs a current branch with configured upstream.
  - Verification method: checkout a detached commit in a fixture repo and run `git pr`.
  - Expected evidence: non-zero exit; stderr identifies detached HEAD; stdout is empty.

## Environment Checkpoints

- [ ] Checkpoint: required local tools are available.
  - Required tool/service: `git`, `git-url`, Bash, and standard shell tools.
  - Command/status check: `command -v git`; `git --version`; `command -v git-url`; `git url`; `bash --version`.
  - Blocking if unavailable: yes for implementation/runtime; no for design on this machine because tools are currently present.

- [ ] Checkpoint: GitHub remote refs are visible or deterministically mocked.
  - Required tool/service: read access to configured upstream GitHub remote for live validation, or deterministic fake `git ls-remote` output for automated tests.
  - Command/status check: `git ls-remote <remote> 'refs/heads/<upstream-branch>' 'refs/pull/*/head'` for live validation.
  - Blocking if unavailable: yes for live verification; no for design/automated tests if mocked fixtures cover the behavior.

- [ ] Checkpoint: `gh` is not required.
  - Required tool/service: none; `gh` should remain optional/unused.
  - Command/status check: run validation in an environment without `gh`.
  - Blocking if unavailable: no; absence of `gh` is expected.

## Regression Checkpoints

- [ ] Checkpoint: `git-url` remains the URL normalization source.
  - Existing behavior protected: avoid duplicating/diverging from `/home/mrg/dotfiles/git-url` remote URL conversion logic.
  - Verification method: inspect implementation for a call to `git url <remote>` or `git-url <remote>`; compare generated base repo URL with `git url` in fixture remotes where possible.

- [ ] Checkpoint: command is read-only.
  - Existing behavior protected: `git pr` must not modify files, commits, remotes, branches, PRs, or global Git config by default.
  - Verification method: run command in fixture repo and compare `git status --short`, remotes, and config before/after.

- [ ] Checkpoint: no global Git config or dotfiles changes during implementation.
  - Existing behavior protected: implementation should not alter `/home/mrg/dotfiles/gitconfig`, `/home/mrg/dotfiles/git-url`, or user global Git config.
  - Verification method: inspect `git diff` for `/home/mrg/dotfiles` and global config before/after; only `/home/mrg/git-pr` project files should change unless separately approved.
