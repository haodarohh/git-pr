# spec.md

## Raw Request

User asked:

> git-pr 的 readme 寫什麼？
> 用 sdd-discussion 來討論 git-pr 這個專案
> 去參考 dotfiles 裡面的 gitconfig 中 prid 這個 alias
> 還有 dotfiles 裡面的 git-url
> 我希望 git-pr 是一個 git command 會回傳 PR link, 目前先專注在 github 就好

## Interpreted Goal

Build `git-pr` as a Git subcommand that can be invoked from inside a Git repository and returns the GitHub Pull Request link associated with the current branch.

The project should follow the same spirit as the existing `git-url` helper in `/home/mrg/dotfiles/git-url`: a small command-line utility that understands Git remotes/branches, converts Git remote URLs into web URLs, and prints a copyable link.

## User Journey / Expected Commands

- Command/action: install or place executable `git-pr` somewhere on `PATH`.
- Expected result: Git recognizes it as `git pr`.

- Command/action: run `git pr` inside a Git repository whose current branch has a corresponding remote branch that matches a GitHub PR head ref.
- Expected result: stdout contains the matching PR URL, for example `https://github.com/OWNER/REPO/pull/123`.

- Command/action: run `git pr` when no matching PR exists.
- Expected result: command exits non-zero and prints a clear, concise message explaining that no PR was found.

## Default Behavior vs Opt-In Behavior

- Default:
  - Detect repository from current working directory.
  - Detect current branch from Git.
  - Detect the current branch's configured upstream (`@{u}`); do not guess `origin/<current-branch>` as fallback.
  - Derive the upstream remote and branch, resolve the upstream remote branch tip SHA from the remote, then match that SHA against GitHub's `refs/pull/*/head`, adapting the supplied `prid` alias behavior.
  - Return only the PR URL for the matched PR on stdout.
  - Send diagnostics/errors to stderr.
- Opt-in flags/options:
  - Not yet approved. Possible future options may include selecting remote, selecting branch, opening in browser, or including closed PRs.
  - Rich output (title/status/labels) is out of scope for the default behavior.

## Side Effects

- Files:
  - This discussion phase may create/update `README.md`, `spec.md`, and `problems.md`.
  - Future implementation will add executable/source/test files.
- Commits:
  - No commit is required during discussion.
- Installs:
  - No dependency install is approved during discussion.
- Network/external actions:
  - The command needs read-only network access to the configured GitHub remote to resolve upstream branch and `refs/pull/*/head` refs.
  - The command must not rely on GitHub CLI (`gh`).
- Messages/public actions:
  - None.

## In Scope

- Create a Git command named by executable convention `git-pr`, invoked as `git pr`.
- Support GitHub repositories first.
- Resolve the current branch's configured upstream remote branch tip SHA to a matching GitHub Pull Request URL using a `prid`-style lookup against `refs/pull/*/head`.
- Reuse the existing `git url`/`git-url` helper for repository URL normalization/link construction where possible instead of duplicating its remote URL parsing code.
- If direct `git-url` reuse cannot cover a required case, design must explain the minimal additional code needed.
- Parse or obtain support for common GitHub remote URL formats, including:
  - `git@github.com:OWNER/REPO.git`
  - `https://github.com/OWNER/REPO.git`
  - `ssh://git@github.com/OWNER/REPO.git`
- Produce stdout that is easy to copy or pipe.
- Return useful non-zero errors for unsupported remotes, missing branch, missing upstream, missing remote branch, ambiguous PR matches, no Git repository, or no matching PR.
- Reference `/home/mrg/dotfiles/git-url` behavior for URL normalization style.

## Out of Scope

- Non-GitHub hosting providers for the initial version.
- Creating, editing, merging, reviewing, or opening Pull Requests.
- Full GitHub project management features.
- Browser automation unless explicitly approved later.
- Modifying the user's global Git config during initial implementation unless explicitly requested.

## Constraints

- Technical constraints:
  - Must behave as a Git subcommand: executable named `git-pr` on `PATH` should be invokable via `git pr`.
  - Must work from subdirectories inside a Git worktree, not only from repository root.
  - Initial lookup inherits the supplied `prid` caveat: it only matches when the queried SHA equals a PR's tip commit / pre-squash head. The queried SHA should be the current branch's configured upstream remote branch tip, not local `HEAD`, because the local branch may be stale.
  - If multiple PR refs match the same upstream tip SHA, fail with a clear ambiguity error rather than choosing silently.
  - Do not support explicit SHA arguments in v1; the user does not want to copy/paste SHAs.
  - Should avoid surprising side effects; primary behavior is read-only and prints a URL.
- Workflow constraints:
  - SDD phase discipline applies: discussion produces `spec.md` and `problems.md`; design and implementation come later after approval.
- Approval constraints:
  - Dependency installation and global config changes require explicit user approval.

## Technical Context / Stack Constraints

- Existing stack:
  - Repository `/home/mrg/git-pr` is a new local Git repository on branch `main`.
  - Existing `README.md` initially only contained `# git-pr`.
  - `/home/mrg/dotfiles/git-url` is a Bash helper using Git commands plus shell text processing to construct web links.
  - `/home/mrg/dotfiles/gitconfig` contains many aliases and Git helper conventions, including `fpr` for fetching GitHub PR refs.
  - User supplied the missing `prid` alias: it resolves a SHA with `git rev-parse`, runs `git ls-remote origin 'refs/pull/*/head'`, matches rows whose SHA equals the target SHA, extracts the PR number from the ref, and prints the number.
  - User later clarified that `git-pr` should not accept/copy explicit SHA input. Instead, when it needs a SHA, it should resolve the current branch's configured upstream remote branch tip because the local branch may not be updated.
- Required technologies:
  - Git CLI.
  - GitHub URL/PR resolution logic.
- Disallowed technologies:
  - None approved yet, but avoid adding heavy dependencies unless the design justifies them.
- Dependency policy:
  - Prefer no dependency or lightweight standard tools for the first version.
  - `gh` is not available in the current environment, and the user explicitly said not to depend on `gh`.
- Stack decisions deferred to designer?: yes.

## Approved Decisions

- Initial target is GitHub only.
- The project should produce a Git command that returns a PR link.
- The initial PR-number lookup should be based on the supplied `prid` alias, but the target SHA should come from the current branch's remote branch tip, not local `HEAD` and not a user-supplied SHA.
- `git pr` should keep stdout as a pure URL; diagnostics/errors should go to stderr.
- When no matching PR exists, exit non-zero and print a clear no-PR-found diagnostic.
- Do not depend on GitHub CLI (`gh`).
- Reuse the existing `git url`/`git-url` helper for URL-generation/remote-normalization behavior rather than duplicating that code in `git-pr`, unless design proves a small missing piece is necessary.
- The command should be named so that `git pr` works via the Git `git-*` executable convention.

## Open Problems Summary

Canonical detail lives in `problems.md`; summarize only implementation-relevant unresolved items here.

- Blocking clarify?: none known.
- Blocking environment TBD: see `problems.md` for GitHub refs/API/auth/tool availability and `git-url` install contract.
- Blocking spec contradiction: none known.

## Success Criteria

- Running `git pr` from a GitHub repository whose current branch's remote branch tip matches an open PR head ref prints the exact PR URL and nothing else on stdout.
- Running from a subdirectory of the repository still works.
- Common GitHub remote URL formats normalize to `https://github.com/OWNER/REPO` correctly.
- Missing or unsupported states produce clear errors and non-zero exit codes.
- The command is read-only: it does not modify the repo, remotes, branches, PRs, or global Git config by default.

## Acceptance Tests / Validation Commands

- command/manual check: create or use a fixture repo with remote `git@github.com:OWNER/REPO.git`, current branch `feature`, and remote branch `origin/feature` equal to a known PR head SHA while local `HEAD` may be stale.
  - expected result: `git pr` prints `https://github.com/OWNER/REPO/pull/NUMBER`.
- command/manual check: run from a nested subdirectory.
  - expected result: same PR URL is printed.
- command/manual check: run in a repository whose remote is not GitHub.
  - expected result: non-zero exit and unsupported-host message.
- command/manual check: run outside a Git repository.
  - expected result: non-zero exit and clear Git repository error.
- command/manual check: run on a branch with no PR.
  - expected result: non-zero exit and no-PR-found message.

## Environment Status

- repo status:
  - `/home/mrg/git-pr` exists as a Git repo on branch `main` with no commits yet.
- available tools:
  - `git` available at `/home/linuxbrew/.linuxbrew/bin/git`, version `2.54.0`.
  - `git-url` available at `/usr/local/bin/git-url`; `git -C /home/mrg/dotfiles url` returns `https://mrgnas.ddns.net:10443/ggg77599/dotfiles`.
- missing tools:
  - `gh` was not found in the current environment and must not be required.
- dependency gaps:
  - Remote branch tip SHA source is resolved: use the current branch's configured upstream (`@{u}`) only; if no upstream exists, fail clearly.
  - `git`, `curl`, and `git-url` are available on this machine; `gh` is unavailable and intentionally disallowed.
  - No environment blocker for design. Designer still needs to specify whether `git-pr` requires `git-url` on `PATH` or locates the helper relative to an install layout.

## Agent Contracts

### Designer

Input: approved `spec.md`, `problems.md`, environment findings.
Output: `design.md`, `checkpoints.md`, risks, task breakdown, validation strategy.

Designer must turn the supplied `prid` behavior into the concrete lookup design, use the current branch's configured upstream (`@{u}`) as the remote branch source, reuse `git-url` for URL generation where possible, and preserve the read-only command behavior.

### Implementer

Input: approved `spec.md`, approved `design.md`, `checkpoints.md`, approved scope.
Output: code/file changes, command log, assumptions, limitations.

Implementer must not install dependencies or modify global Git configuration without explicit approval.

### Reviewer

Input: `spec.md`, `design.md`, `checkpoints.md`, implementation result, changed files.
Output: spec-compliance verdict first, quality review second, requested fixes.

Reviewer must check quoting, path handling, remote parsing, branch names with special characters, and accidental side effects.

### Verifier

Input: `spec.md`, `checkpoints.md`, reviewer findings, runnable environment.
Output: validation evidence, pass/fail/blocked verdict.

Verifier must test successful and failure paths, including outside-repo and unsupported-remote cases.
