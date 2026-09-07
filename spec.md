# spec.md

## Raw Request

User asked to build `git-pr` as a Git subcommand that returns the Pull/Merge Request link for the current branch, reusing the existing `git-url` helper and the spirit of the older `prid` alias.

Later approved behavior expanded the initial GitHub-only idea to support both GitHub PRs and GitLab-style MRs, including one explicitly mapped self-hosted GitLab domain placeholder.

## Interpreted Goal

Build `git-pr` as a small read-only Git subcommand, invoked as `git pr [remote]`, that prints the PR/MR URL for the current branch on the selected remote.

The command should use `git url <remote>` / `git-url` as the source of repository web URL normalization and should determine the hosting platform from that normalized base URL, not from the remote name and not from branch upstream configuration.

## User Journey / Expected Commands

- Command/action: install or place executable `git-pr` somewhere on `PATH`.
  - Expected result: Git recognizes it as `git pr`.

- Command/action: run `git pr` inside a Git repository whose current branch exists on `origin` and has a matching GitHub PR head ref.
  - Expected result: stdout contains the matching PR URL, for example `https://github.com/OWNER/REPO/pull/123`.

- Command/action: run `git pr gitlab` inside a Git repository whose current branch exists on remote `gitlab` and has a matching GitLab MR head ref.
  - Expected result: stdout contains the matching MR URL, for example `https://gitlab.example.com/OWNER/REPO/-/merge_requests/456`.

- Command/action: run `git pr <remote>` for any configured remote.
  - Expected result: the selected remote is used for both `git url <remote>` and `git ls-remote <remote> ...`; platform is inferred from the normalized base URL.

- Command/action: run `git pr` when no matching PR/MR exists.
  - Expected result: command exits non-zero, outputs the create PR/MR URL on stdout, and prints a clear, concise message on stderr explaining that no request was found.

- Command/action: run `git pr -c` or `git pr --create [remote]`.
  - Expected result: command generates and outputs the create PR/MR URL on stdout immediately and exits 0.

## Default Behavior vs Opt-In Behavior

- Default:
  - Detect repository from current working directory.
  - Detect current branch from Git.
  - Select remote `origin`.
  - Use the current branch name as the remote branch name on the selected remote: `refs/heads/<current-branch>`.
  - Resolve that selected remote branch tip SHA and match it against the platform-specific request refs.
  - Return only the PR/MR URL on stdout.
  - Send diagnostics/errors to stderr.
- Positional remote selector:
  - `git pr <remote>` selects a different remote.
  - Exactly one positional remote may be supplied.
  - Options such as `--remote`, `-r`, branch selection, and SHA selection are not supported in v1.
- Direct create URL flag:
  - `git pr -c` or `git pr --create` immediately generates the create PR/MR URL and exits 0.
  - Can be combined with a remote selector, e.g., `git pr -c gitlab`.
  - Incompatible with numeric pr-number.
- Platform detection:
  - `https://github.com/...` from `git url <remote>` means GitHub.
  - `https://gitlab.com/...` from `git url <remote>` means GitLab.
  - `https://this_is_my_own_special.rule...` is an approved placeholder for the user's self-hosted GitLab mapping.
  - The remote name itself does not determine platform. A remote named `gitlab` that normalizes to an unsupported base URL must still fail unsupported-host.

## Side Effects

- Files:
  - This documentation sync updates `README.md`, `spec.md`, `problems.md`, `design.md`, `checkpoints.md`, `review.md`, and `verification.md`.
  - The existing implementation file `git-pr` and test script `test_git_pr.sh` are intentionally not modified by this documentation-only sync.
- Commits:
  - No commit is required by default.
- Installs:
  - No dependency install is approved.
- Network/external actions:
  - The command needs read-only access to the selected remote for `git ls-remote`.
  - The command must not rely on GitHub CLI (`gh`) or GitLab CLI (`glab`).
- Messages/public actions:
  - None.

## In Scope

- Git command named by executable convention `git-pr`, invoked as `git pr`.
- Current repository and current branch.
- Default remote `origin`.
- One optional positional remote selector: `git pr <remote>`.
- GitHub PR lookup using `refs/pull/*/head`.
- GitLab MR lookup using `refs/merge-requests/*/head`.
- Platform detection from `git url <remote>` normalized base URL.
- Approved self-hosted GitLab domain mapping represented in docs by the placeholder `https://this_is_my_own_special.rule...`.
- Reuse `git url`/`git-url` for repository URL normalization/link construction.
- Produce stdout that is easy to copy or pipe.
- Generate create PR/MR URL when no matching PR/MR exists (printed to stdout while exiting non-zero) or when `-c` / `--create` is explicitly provided (exiting 0).
- Return useful non-zero errors for unsupported remotes, missing branch, missing selected remote branch, ambiguous request matches, no Git repository, detached HEAD, unsupported host, missing `git-url`, or no matching PR/MR.

## Out of Scope

- Using the current branch's configured upstream to choose a remote or upstream branch.
- Guessing a different branch name from upstream config.
- Accepting explicit SHA or branch arguments.
- `--remote` / `-r` flags in v1.
- Creating, editing, merging, reviewing, or opening PRs/MRs.
- Browser automation.
- Global Git config or dotfiles changes.
- Adding GitHub/GitLab API or CLI dependencies.
- Supporting arbitrary self-hosted GitLab domains without an explicit mapping.

## Constraints

- Technical constraints:
  - Must behave as a Git subcommand: executable named `git-pr` on `PATH` should be invokable via `git pr`.
  - Must work from subdirectories inside a Git worktree, not only from repository root.
  - Must use the selected remote consistently for URL normalization and request-ref lookup.
  - Must not infer platform from remote name.
  - If multiple request refs match the same selected remote branch tip SHA, fail with a clear ambiguity error rather than choosing silently.
  - Do not support explicit SHA or branch arguments in v1.
  - Should avoid surprising side effects; primary behavior is read-only and prints a URL.
- Workflow constraints:
  - SDD phase discipline applies; requirement changes should be reflected in artifacts before code/design claims.
- Approval constraints:
  - Dependency installation, global config changes, pushing, and publishing require explicit user approval.

## Technical Context / Stack Constraints

- Existing stack:
  - Repository `/home/mrg/git-pr` contains the Bash executable `git-pr`, shell test script `test_git_pr.sh`, README, and SDD artifacts.
  - `/home/mrg/dotfiles/git-url` is a Bash helper using Git commands plus shell text processing to construct web links.
  - The earlier `prid` alias inspired the SHA-to-request-ref matching approach.
- Required technologies:
  - Bash.
  - Git CLI.
  - Existing `git-url` helper available on `PATH` and callable through `git url <remote>`.
- Disallowed technologies:
  - `gh` and `glab` are not required and should not be dependencies.
- Dependency policy:
  - Prefer no new dependencies for this helper.

## Approved Decisions

- The command is invoked as `git pr` via executable `git-pr`.
- `git pr` defaults to remote `origin`.
- `git pr <remote>` selects another configured remote.
- Platform is derived from the normalized base URL returned by `git url <remote>`.
- Supported v1 platforms:
  - GitHub: `https://github.com/...` -> PR URL path `/pull/<number>`.
  - GitLab: `https://gitlab.com/...` -> MR URL path `/-/merge_requests/<iid>`.
  - Approved self-hosted GitLab placeholder: `https://this_is_my_own_special.rule...` -> MR URL path `/-/merge_requests/<iid>`.
- Lookup uses the selected remote branch tip for the current branch name: `refs/heads/<current-branch>`.
- Lookup uses platform-specific request-head refs:
  - GitHub: `refs/pull/*/head`.
  - GitLab: `refs/merge-requests/*/head`.
- Stdout should remain a pure URL on success; diagnostics/errors should go to stderr.
- When no matching request exists, exit non-zero and print a clear no-request-found diagnostic.
- Do not depend on GitHub CLI (`gh`) or GitLab CLI (`glab`).
- Reuse the existing `git url`/`git-url` helper for URL generation/normalization.

## Open Problems Summary

Canonical detail lives in `problems.md`; summarize only implementation-relevant unresolved items here.

- Blocking clarify?: none known.
- Blocking environment TBD: live remote visibility depends on access to each selected remote; deterministic fixtures cover the core behavior.
- Blocking spec contradiction: none known after this documentation sync.

## Success Criteria

- Running `git pr` from a GitHub repository whose current branch's selected remote branch tip matches an open PR head ref prints the exact PR URL and nothing else on stdout.
- Running `git pr gitlab` from a GitLab-style repository whose current branch's selected remote branch tip matches an MR head ref prints the exact MR URL and nothing else on stdout.
- Running from a subdirectory of the repository still works.
- Common GitHub remote URL formats normalize through `git-url` to `https://github.com/OWNER/REPO` correctly.
- GitLab/self-hosted mapped remote URLs normalize through `git-url` and use GitLab MR refs/URL format.
- Missing or unsupported states produce clear errors and non-zero exit codes.
- The command is read-only: it does not modify the repo, remotes, branches, PRs/MRs, or global Git config by default.

## Acceptance Tests / Validation Commands

- command: `bash -n git-pr`
  - expected result: syntax check passes.
- command: `bash -n test_git_pr.sh`
  - expected result: syntax check passes.
- command: `./test_git_pr.sh`
  - expected result: deterministic fixture tests pass for GitHub, GitLab, remote selector, error cases, and stale local branch behavior.
- command: `git diff --check`
  - expected result: no whitespace errors.
- optional command/manual check: run `PATH=/home/mrg/git-pr:$PATH git pr` in a real repository with a known PR/MR.
  - expected result: URL matches the selected remote and platform.

## Agent Contracts

### Designer

Input: approved `spec.md`, `problems.md`, environment findings.
Output: `design.md`, `checkpoints.md`, risks, task breakdown, validation strategy.

Designer must preserve the current approved behavior: default remote `origin`, optional one positional remote, platform from `git url <remote>`, GitHub/GitLab request refs, and no upstream-based remote selection.

### Implementer

Input: approved `spec.md`, approved `design.md`, `checkpoints.md`, approved scope.
Output: code/file changes, command log, assumptions, limitations.

Implementer must not install dependencies, modify global Git config, or change `git-pr` / `test_git_pr.sh` during a documentation-only sync unless explicitly approved.

### Reviewer

Input: `spec.md`, `design.md`, `checkpoints.md`, implementation result, changed files.
Output: spec-compliance verdict first, quality review second, requested fixes.

Reviewer must check quoting, path handling, remote parsing, branch names with special characters, platform detection from base URL, and accidental side effects.

### Verifier

Input: `spec.md`, `checkpoints.md`, reviewer findings, runnable environment.
Output: validation evidence, pass/fail/blocked verdict.

Verifier must test successful and failure paths, including outside-repo, unsupported-host, GitHub PR, GitLab MR, selected remote, and stale local branch cases.
