# design.md

## Design Summary

- Summary: Implement `git-pr` as a small Bash Git subcommand that selects `origin` by default or one positional remote, resolves the selected remote's tip for the current branch name, finds the matching GitHub PR or GitLab MR head ref, and prints the exact request URL.
- Approved spec version/source: `/home/mrg/git-pr/spec.md` after the later approved behavior update for `git pr origin`, `git pr gitlab`, and self-hosted GitLab mapping.
- Critical correction from older artifacts: the implementation does not use configured upstream to choose the remote/branch. The selected remote is explicit: `origin` by default or the single positional remote argument.

## Architecture And Module Boundaries

- Selected architecture: single executable shell CLI named `git-pr`, plus shell-based verification tests/fixtures.
- Module boundaries:
  - `git-pr`: production command. Owns argument validation, Git repo/branch discovery, selected remote validation, platform selection, remote ref lookup, request-number extraction, error handling, and final URL assembly.
  - `git-url`: existing external helper. Owns Git remote URL normalization and base repository web URL generation. `git-pr` calls `git url <remote>` instead of copying remote URL conversion logic.
  - `test_git_pr.sh`: deterministic shell tests using temporary repositories, bare remotes, and a fake `git-url` where needed.
- Ownership notes:
  - `spec.md` remains source of product truth.
  - `design.md` records the implementation design and its tradeoffs.
  - `checkpoints.md` is verifier-owned evidence checklist.

## Technology Stack

- Required stack constraints from `spec.md`:
  - Git CLI is required.
  - Bash is the implementation language.
  - `gh`/`glab` must not be required.
  - `git-url` behavior should be reused for URL normalization/link construction.
  - No dependency installs or global Git config changes without explicit approval.
- Selected technologies:
  - Bash script executable `git-pr`.
  - Standard Git commands: `git rev-parse`, `git symbolic-ref`, `git remote get-url`, `git ls-remote`.
  - Standard POSIX-ish shell tools available on the system: `awk`, `sed`, `paste`, `printf`, `mktemp` for tests.
  - Existing `git-url` command on `PATH` for base repo URL generation through `git url <remote>`.
- New dependencies:
  - None.
- Rationale:
  - Bash matches the existing `/home/mrg/dotfiles/git-url` style and keeps the tool easy to install as a Git subcommand.
  - `git ls-remote` avoids hosting-provider CLI/API auth complexity.
  - Requiring `git-url` on `PATH` avoids duplicating URL normalization logic and matches the user's explicit preference.

## Data Flow And Interfaces

- Data flow:
  1. User runs `git pr` or `git pr <remote>` from anywhere inside a Git worktree.
  2. Git dispatches to executable `git-pr` found on `PATH`.
  3. `git-pr` validates arguments:
     - `-h` / `--help` prints usage.
     - `--remote`, `-r`, `--remote=<remote>`, and other `--*` options are rejected.
     - zero positional args means selected remote `origin`.
     - one positional arg means selected remote `<remote>`.
     - more than one positional arg fails.
  4. `git-pr` verifies it is inside a Git worktree with `git rev-parse --is-inside-work-tree`.
  5. `git-pr` gets the current branch name with `git symbolic-ref --quiet --short HEAD`; detached HEAD is an error.
  6. `git-pr` verifies the selected remote exists with `git remote get-url <remote>`.
  7. It builds the selected remote branch ref from the current branch name:
     - `merge_ref=refs/heads/<current-branch>`.
     - This is intentionally not derived from `@{u}`.
  8. It requires `git-url` on `PATH` and calls `git url <remote>` to get the normalized base URL.
  9. It detects platform from the base URL:
     - `https://github.com/*` -> GitHub.
     - `https://gitlab.com/*` -> GitLab.
     - `https://this_is_my_own_special.rule*` -> GitLab self-host mapping placeholder.
     - anything else -> unsupported host.
  10. It chooses platform-specific request refs and URL path:
      - GitHub: `refs/pull/*/head`, URL path `pull`.
      - GitLab: `refs/merge-requests/*/head`, URL path `-/merge_requests`.
  11. It uses one `git ls-remote <remote> <branch-ref> <request-ref-pattern>` call to read the selected remote branch tip and request refs.
  12. It extracts the selected remote branch SHA from the branch ref row.
  13. It finds request refs whose SHA equals the selected remote branch SHA.
  14. If zero matches, fail with a no-request-found diagnostic.
  15. If more than one match, fail with an ambiguity diagnostic listing request numbers.
  16. On one match, print exactly `<base-url>/<request-url-path>/<number>` to stdout.

- Interfaces / contracts:
  - User command: `git pr [remote]`.
  - Production executable name: `git-pr`.
  - Runtime dependency contract: `git`, `git-url`, Bash, and standard shell tools must be on `PATH`.
  - Stdout contract:
    - success: exactly one PR/MR URL plus trailing newline.
    - failure: empty stdout.
  - Stderr contract:
    - diagnostics/errors only.
  - Exit code contract:
    - `0` success.
    - non-zero for all failures.

- Error handling:
  - Outside Git repo: fail `not inside a git worktree`.
  - Detached HEAD: fail `current HEAD is detached; git-pr requires a branch`.
  - Missing selected remote: fail `no such remote: <remote>`.
  - `git-url` missing or failing: fail `git-url is required but unavailable on PATH` or `git-url failed to produce a repository URL for remote: <remote>`.
  - Base URL unsupported: fail `unsupported remote host for v1: <base-url>`.
  - Selected remote branch missing: fail `remote branch not found: <remote> refs/heads/<branch>`.
  - No request ref matches selected remote branch SHA: fail `no pull request found for <remote>/<branch>` or `no merge request found for <remote>/<branch>`.
  - Multiple request refs match selected remote branch SHA: fail `ambiguous pull request refs ...` or `ambiguous merge request refs ...`.
  - Network/auth failure from `git ls-remote`: propagate a concise diagnostic and non-zero exit.

## File-Level Change Expectations

- Files expected to change for this documentation sync:
  - `README.md`: document current remote/platform behavior.
  - `spec.md`: replace stale upstream-only requirements with current selected-remote requirements.
  - `problems.md`: record the resolved requirement change and remaining risks.
  - `design.md`: align design with the implemented selected-remote/platform-from-base-URL flow.
  - `checkpoints.md`: align verification checkpoints with current behavior.
  - `review.md`: align review evidence with current behavior.
  - `verification.md`: align verification evidence with current behavior.
- Files intentionally left unchanged for this documentation sync:
  - `git-pr`.
  - `test_git_pr.sh`.
  - `/home/mrg/dotfiles/git-url`.
  - `/home/mrg/dotfiles/gitconfig`.

## Acceptance Criteria In Implementation Terms

- Criterion: `git pr` dispatches to `git-pr`.
  - Implementation expectation: `git-pr` is executable and can be placed in a temporary `PATH`; tests invoke `git pr` rather than only `./git-pr`.

- Criterion: default origin GitHub lookup prints a pure PR URL.
  - Implementation expectation: selected remote is `origin`; mocked or real refs include exactly one `refs/pull/<N>/head` row whose SHA equals `refs/heads/<current-branch>` on `origin`; stdout is exactly `https://github.com/OWNER/REPO/pull/<N>`.

- Criterion: positional GitLab remote lookup prints a pure MR URL.
  - Implementation expectation: selected remote is `gitlab`; normalized base URL maps to GitLab; mocked or real refs include exactly one `refs/merge-requests/<N>/head` row whose SHA equals `refs/heads/<current-branch>` on `gitlab`; stdout is exactly `<base-url>/-/merge_requests/<N>`.

- Criterion: platform comes from base URL, not remote name.
  - Implementation expectation: a remote named `gitlab-other` that normalizes to an unsupported base URL fails unsupported-host even if its name contains `gitlab`.

- Criterion: stale local branch uses selected remote branch tip.
  - Implementation expectation: fixture local `HEAD` differs from selected remote branch SHA; command still uses `git ls-remote <remote> refs/heads/<current-branch>` and returns the request for that SHA.

- Criterion: no `gh`/`glab` dependency.
  - Implementation expectation: tests run with a controlled `PATH` containing `git`, `git-pr`, `git-url`, and shell tools but no hosting-provider CLI.

- Criterion: `git-url` is URL normalization source.
  - Implementation expectation: production command calls `git url <remote>` and does not reimplement SSH/HTTPS remote URL conversion.

- Criterion: read-only behavior.
  - Implementation expectation: running `git pr` does not change `git status --short`, remotes, branch config, files, commits, or global config.

## Task Breakdown

- [x] Task: Add production executable `git-pr`.
  - Files: `git-pr`.
  - Validation: `PATH=$PWD:$PATH git pr` dispatch smoke test and deterministic tests.

- [x] Task: Implement CLI guardrails and repo/branch discovery.
  - Files: `git-pr`.
  - Validation: outside-repo, detached-HEAD, unsupported option, and too-many-argument tests.

- [x] Task: Implement selected remote behavior.
  - Files: `git-pr`.
  - Validation: default `origin`, positional `gitlab`, missing selected remote, and remote-name-does-not-determine-platform tests.

- [x] Task: Implement platform detection from `git url <remote>`.
  - Files: `git-pr`.
  - Validation: GitHub, GitLab/self-host placeholder, unsupported base URL, and missing `git-url` tests.

- [x] Task: Implement remote ref lookup and request-number extraction.
  - Files: `git-pr`.
  - Validation: success, no match, ambiguous matches, missing remote branch, stale local branch, GitHub PR refs, and GitLab MR refs.

- [x] Task: Add test script/fixtures.
  - Files: `test_git_pr.sh`.
  - Validation: deterministic shell tests pass locally without `gh`/`glab`.

- [x] Task: Update README after implementation.
  - Files: `README.md`.
  - Validation: README documents usage, dependencies, success output, failure modes, supported hosts, and exact-ref caveat.

## Validation Strategy

- Automated checks:
  - `bash -n git-pr`.
  - `bash -n test_git_pr.sh`.
  - `./test_git_pr.sh`.
  - `git diff --check`.
  - `shellcheck git-pr test_git_pr.sh` only if `shellcheck` is already installed; do not install it without approval.
- Manual/live checks:
  - Run `PATH=/home/mrg/git-pr:$PATH git pr` in a controlled repo or a real repo with known PR/MR refs.
  - Live checks are useful but not mandatory for every documentation-only sync because deterministic local bare-remote fixtures cover the core behavior.

## Risks, Tradeoffs, And Assumptions

- Risk: `git-url` runtime dependency may be missing on another machine.
  - Tradeoff: requiring `git-url` on `PATH` avoids duplicating URL normalization logic and matches the user's explicit preference.
  - Assumption: target environment will install `git-url` alongside or before `git-pr`.
  - Rollback / recovery note: fail clearly; user can install `git-url` or later approve shared helper extraction.

- Risk: request-ref lookup only matches exact request head refs.
  - Tradeoff: this is simple, no provider CLI/API dependency, and aligns with the supplied `prid` style, but it will not find squash-merged commits or arbitrary historical SHAs.
  - Assumption: v1 is intended for current branch to current request lookup, not archaeology.
  - Rollback / recovery note: future design can add an opt-in provider API fallback.

- Risk: selected-remote behavior ignores upstream configuration.
  - Tradeoff: `git pr origin`, `git pr gitlab`, and `git pr <remote>` become explicit and predictable across GitHub/GitLab remotes, but users whose branch upstream differs from the chosen remote must pass the intended remote explicitly or align branch names.
  - Assumption: the current branch name should be used as the selected remote branch name in v1.
  - Rollback / recovery note: a future option could add upstream-aware mode without changing the default.

- Risk: self-hosted GitLab support is currently explicit mapping only.
  - Tradeoff: avoids falsely treating arbitrary HTTPS hosts as GitLab.
  - Assumption: approved self-hosted domains can be added deliberately as mappings.
  - Rollback / recovery note: future config-driven host mappings could replace hard-coded mappings.
