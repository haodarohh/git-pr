# checkpoints.md

## Acceptance Checkpoints

- [ ] Checkpoint: `git pr` is recognized as a Git subcommand.
  - Source requirement: executable named `git-pr` on `PATH` should be invokable as `git pr`.
  - Verification method: put implementation on a test `PATH`; run `git pr` from a fixture repo.
  - Expected evidence: Git dispatches to the project command rather than reporting an unknown subcommand.

- [ ] Checkpoint: default `origin` GitHub PR lookup succeeds.
  - Source requirement: `git pr` defaults to selected remote `origin`.
  - Verification method: fixture repo or real repo where `origin` has `refs/heads/<current-branch>` equal to exactly one `refs/pull/<N>/head` ref.
  - Expected evidence: exit code `0`; stdout is exactly `https://github.com/OWNER/REPO/pull/NUMBER`; stderr is empty.

- [ ] Checkpoint: positional GitLab remote MR lookup succeeds.
  - Source requirement: `git pr <remote>` selects that remote; GitLab-style base URLs use `refs/merge-requests/*/head`.
  - Verification method: fixture with remote `gitlab` whose `git url gitlab` output maps to GitLab/self-host placeholder and whose current branch tip equals exactly one MR head ref.
  - Expected evidence: exit code `0`; stdout is exactly `<base-url>/-/merge_requests/NUMBER`; stderr is empty.

- [ ] Checkpoint: selected remote controls lookup.
  - Source requirement: selected remote is `origin` by default or the single positional remote argument.
  - Verification method: fixture with both `origin` and `gitlab` remotes containing different request refs.
  - Expected evidence: `git pr` returns the origin/GitHub PR URL; `git pr gitlab` returns the gitlab/GitLab MR URL.

- [ ] Checkpoint: platform comes from `git url <remote>`, not remote name.
  - Source requirement: hosting style is determined from normalized base URL.
  - Verification method: remote name contains `gitlab` but fake `git-url` returns unsupported base URL.
  - Expected evidence: non-zero exit; stderr says unsupported remote host; stdout is empty.

- [ ] Checkpoint: local stale branch still resolves using selected remote branch tip.
  - Source requirement: use remote branch tip from `git ls-remote <remote> refs/heads/<current-branch>`, not local `HEAD`.
  - Verification method: fixture where local `HEAD` differs from selected remote branch tip, but remote branch tip matches a request head ref.
  - Expected evidence: command returns the request for the selected remote branch tip, not a result based on local `HEAD`.

- [ ] Checkpoint: `--remote`, `-r`, and `--remote=<remote>` are rejected in v1.
  - Source requirement: v1 uses one optional positional remote only.
  - Verification method: run `git pr --remote origin`, `git pr -r origin`, and `git pr --remote=origin`.
  - Expected evidence: non-zero exit; stderr explains unsupported option; stdout is empty.

- [ ] Checkpoint: more than one positional argument is rejected.
  - Source requirement: exactly zero or one positional remote argument is supported.
  - Verification method: run `git pr HEAD extra` or equivalent.
  - Expected evidence: non-zero exit; stderr explains only one remote can be specified; stdout is empty.

- [ ] Checkpoint: missing selected remote fails clearly.
  - Source requirement: the selected remote must exist in the current repository.
  - Verification method: run `git pr gitlab` in a repo without a `gitlab` remote.
  - Expected evidence: non-zero exit; stderr says `no such remote: gitlab`; stdout is empty.

- [ ] Checkpoint: no matching GitHub PR fails clearly.
  - Source requirement: missing PR should not emit a bogus URL.
  - Verification method: fixture where selected remote branch tip has no matching `refs/pull/*/head` ref.
  - Expected evidence: non-zero exit; stderr says no pull request was found; stdout is empty.

- [ ] Checkpoint: no matching GitLab MR fails clearly.
  - Source requirement: missing MR should not emit a bogus URL.
  - Verification method: fixture where selected remote branch tip has no matching `refs/merge-requests/*/head` ref.
  - Expected evidence: non-zero exit; stderr says no merge request was found; stdout is empty.

- [ ] Checkpoint: ambiguous matching GitHub PR refs fail clearly.
  - Source requirement: multiple matching PR refs should not be silently resolved.
  - Verification method: mocked/bare remote output with two `refs/pull/*/head` refs for the same SHA.
  - Expected evidence: non-zero exit; stderr identifies ambiguity and PR numbers; stdout is empty.

- [ ] Checkpoint: ambiguous matching GitLab MR refs fail clearly.
  - Source requirement: multiple matching MR refs should not be silently resolved.
  - Verification method: mocked/bare remote output with two `refs/merge-requests/*/head` refs for the same SHA.
  - Expected evidence: non-zero exit; stderr identifies ambiguity and MR numbers; stdout is empty.

- [ ] Checkpoint: missing selected remote branch fails clearly.
  - Source requirement: selected remote branch tip must be resolvable from the selected remote.
  - Verification method: fixture selected remote lacks `refs/heads/<current-branch>`.
  - Expected evidence: non-zero exit; stderr says remote branch was not found; stdout is empty.

- [ ] Checkpoint: unsupported base URL is rejected for v1.
  - Source requirement: only GitHub, GitLab.com, and explicitly mapped self-hosted GitLab placeholder are supported.
  - Verification method: fake or fixture `git-url` returns a non-supported URL.
  - Expected evidence: non-zero exit; stderr says unsupported remote host; stdout is empty.

- [ ] Checkpoint: missing `git-url` fails clearly.
  - Source requirement: URL normalization is delegated to `git-url`.
  - Verification method: run with a controlled `PATH` where `git-url`/`git url` is unavailable or returns non-zero.
  - Expected evidence: non-zero exit; stderr says `git-url` is required/unavailable; stdout is empty.

- [ ] Checkpoint: nested subdirectory execution works.
  - Source requirement: command works from subdirectories inside a Git worktree.
  - Verification method: run from a nested directory in a fixture repo.
  - Expected evidence: same request URL/result as repository root.

- [ ] Checkpoint: outside Git repo fails clearly.
  - Source requirement: command requires a Git worktree.
  - Verification method: run from a temporary directory that is not a Git repository.
  - Expected evidence: non-zero exit; stderr identifies not being inside a Git worktree; stdout is empty.

- [ ] Checkpoint: detached HEAD fails clearly.
  - Source requirement: command needs a current branch name.
  - Verification method: checkout a detached commit in a fixture repo and run `git pr`.
  - Expected evidence: non-zero exit; stderr identifies detached HEAD; stdout is empty.

## Environment Checkpoints

- [ ] Checkpoint: required local tools are available.
  - Required tool/service: `git`, `git-url`, Bash, and standard shell tools.
  - Command/status check: `command -v git`; `git --version`; `command -v git-url`; `git url`; `bash --version`.
  - Blocking if unavailable: yes for implementation/runtime; no for documentation-only sync if tests already provide evidence.

- [ ] Checkpoint: selected remote refs are visible or deterministically mocked.
  - Required tool/service: read access to configured selected remote for live validation, or deterministic bare-remote fixture output for automated tests.
  - Command/status check: `git ls-remote <remote> 'refs/heads/<current-branch>' '<request-ref-pattern>'` for live validation.
  - Blocking if unavailable: yes for live verification; no for automated tests if mocked fixtures cover the behavior.

- [ ] Checkpoint: `gh` and `glab` are not required.
  - Required tool/service: none; hosting-provider CLIs should remain optional/unused.
  - Command/status check: run validation in an environment without `gh`/`glab`.
  - Blocking if unavailable: no; absence is expected.

## Regression Checkpoints

- [ ] Checkpoint: `git-url` remains the URL normalization source.
  - Existing behavior protected: avoid duplicating/diverging from `/home/mrg/dotfiles/git-url` remote URL conversion logic.
  - Verification method: inspect implementation for a call to `git url <remote>` or `git-url <remote>`; compare generated base repo URL with `git url` in fixture remotes where possible.

- [ ] Checkpoint: command is read-only.
  - Existing behavior protected: `git pr` must not modify files, commits, remotes, branches, PRs/MRs, or global Git config by default.
  - Verification method: run command in fixture repo and compare `git status --short`, remotes, and config before/after.

- [ ] Checkpoint: documentation-only sync does not modify implementation/test files.
  - Existing behavior protected: this task explicitly must not touch `git-pr` or `test_git_pr.sh`.
  - Verification method: inspect `git diff --name-only` and confirm only README/SDD artifact files changed.

- [ ] Checkpoint: no global Git config or dotfiles changes during implementation/documentation sync.
  - Existing behavior protected: implementation should not alter `/home/mrg/dotfiles/gitconfig`, `/home/mrg/dotfiles/git-url`, or user global Git config.
  - Verification method: inspect changed paths; only `/home/mrg/git-pr` project files should change unless separately approved.
