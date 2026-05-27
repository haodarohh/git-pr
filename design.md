# design.md

## Design Summary

- Summary: Implement `git-pr` as a small Bash Git subcommand that resolves the current branch's configured upstream remote branch tip SHA, finds the matching GitHub `refs/pull/*/head` ref, and prints the exact GitHub PR URL. It should be read-only, dependency-light, and reuse `git-url` for repository web URL normalization.
- Approved spec version/source: `/home/mrg/git-pr/spec.md` after `sdd-check` verdict `READY_WITH_NOTES`, with user approval to proceed via `sdd-design`.

## Architecture And Module Boundaries

- Selected architecture: single executable shell CLI named `git-pr`, plus shell-based verification tests/fixtures.
- Module boundaries:
  - `git-pr`: production command. Owns argument validation, Git repo/upstream discovery, remote ref lookup, PR-number extraction, error handling, and final URL assembly.
  - `git-url`: existing external helper. Owns Git remote URL normalization and base repository web URL generation. `git-pr` should call it instead of copying its remote URL conversion logic.
  - Test fixtures/scripts: own temporary repositories, fake remotes, fake `git-url` where needed, and validation of stdout/stderr/exit codes.
- Ownership notes:
  - `spec.md` remains source of product truth.
  - `design.md` selects Bash/no-new-dependency implementation.
  - `checkpoints.md` is verifier-owned evidence checklist.

## Technology Stack

- Required stack constraints from `spec.md`:
  - Git CLI is required.
  - Initial support is GitHub only.
  - `gh` must not be required.
  - `git-url` behavior should be reused for URL normalization/link construction.
  - No dependency installs or global Git config changes without explicit approval.
- Selected technologies:
  - Bash script executable `git-pr`.
  - Standard Git commands: `git rev-parse`, `git config`, `git ls-remote`.
  - Standard POSIX-ish shell tools available on the system: `awk`, `sed`, `grep`, `printf`, `mktemp` for tests.
  - Existing `git-url` command on `PATH` for base repo URL generation.
- New dependencies:
  - None.
  - `curl` is available but not needed for v1 because `git ls-remote` is sufficient for the approved `prid`-style lookup.
- Rationale:
  - Bash matches the existing `/home/mrg/dotfiles/git-url` style and keeps the tool easy to install as a Git subcommand.
  - `git ls-remote` avoids GitHub CLI and GitHub REST auth complexity.
  - Requiring `git-url` on `PATH` is explicit and honest; hidden relative-path discovery would make the helper harder to reason about. If `git-url` is missing, fail clearly.

## Data Flow And Interfaces

- Data flow:
  1. User runs `git pr` from anywhere inside a Git worktree.
  2. Git dispatches to executable `git-pr` found on `PATH`.
  3. `git-pr` validates arguments. v1 accepts no positional SHA/branch arguments.
  4. `git-pr` verifies it is inside a Git worktree with `git rev-parse --is-inside-work-tree`.
  5. `git-pr` gets the current branch name with `git symbolic-ref --quiet --short HEAD` or equivalent. Detached HEAD is an error.
  6. `git-pr` reads upstream config without guessing:
     - remote: `git config --get branch.<branch>.remote`
     - merge ref: `git config --get branch.<branch>.merge`
     - expected merge ref shape: `refs/heads/<upstream-branch>`
  7. If either upstream value is missing, fail with `no upstream configured for current branch: <branch>`.
  8. Resolve the upstream branch tip from the remote:
     - `git ls-remote <remote> <merge-ref>`
     - expect exactly one SHA/ref row.
  9. Query GitHub PR head refs from the same remote:
     - `git ls-remote <remote> 'refs/pull/*/head'`
  10. Extract PR numbers whose SHA equals the upstream branch tip:
      - match ref shape `refs/pull/<number>/head`.
  11. If zero matches, fail with no-PR-found diagnostic.
  12. If more than one match, fail with ambiguity diagnostic listing PR numbers.
  13. Generate base repo URL with existing helper:
      - `git url <remote>` or `git-url <remote>` through Git dispatch; prefer `git url <remote>` because it matches user-facing helper style.
  14. Validate the base URL is GitHub for v1:
      - accepted prefix: `https://github.com/`
      - if not GitHub, fail with unsupported-remote diagnostic.
  15. Print exactly `<base-url>/pull/<number>` to stdout.

- Interfaces / contracts:
  - User command: `git pr`
  - Production executable name: `git-pr`
  - Runtime dependency contract: `git`, `git-url`, and standard shell tools must be on `PATH`.
  - Stdout contract:
    - success: exactly one PR URL plus trailing newline.
    - failure: empty stdout.
  - Stderr contract:
    - diagnostics/errors only.
  - Exit code contract:
    - `0` success.
    - non-zero for all failures.

- Error handling:
  - Outside Git repo: fail `not inside a git worktree`.
  - Detached HEAD: fail `current HEAD is detached; git-pr requires a branch with an upstream`.
  - Missing upstream remote/merge config: fail `no upstream configured for current branch: <branch>`.
  - Upstream merge ref is not `refs/heads/*`: fail unsupported upstream ref diagnostic.
  - Upstream branch missing on remote: fail `upstream branch not found on remote: <remote> <merge-ref>`.
  - `git-url` missing or failing: fail `git-url is required but unavailable` or include `git url` failure.
  - Base URL not GitHub: fail `unsupported remote host for v1: <base-url>`.
  - No PR ref matches upstream SHA: fail `no pull request found for upstream <remote>/<branch>`.
  - Multiple PR refs match upstream SHA: fail `ambiguous pull request refs for upstream <remote>/<branch>: <numbers>`.
  - Network/auth failure from `git ls-remote`: propagate a concise diagnostic and non-zero exit.

## File-Level Change Expectations

- Files expected to change:
  - `README.md`: document install/use/error behavior after implementation.
  - `checkpoints.md`: may be refined if implementation discovers test details, without changing product requirements.
- Files expected to be added:
  - `git-pr`: Bash executable production command.
  - `test_git_pr.sh` or `tests/git-pr.bash`: shell validation script using temporary fixtures.
  - Optional `fixtures/` only if tests need static sample `ls-remote` outputs; prefer generated temp fixtures if simple.
- Files intentionally left unchanged:
  - `/home/mrg/dotfiles/git-url`: do not change during this project unless a separate approved task asks for it.
  - `/home/mrg/dotfiles/gitconfig`: do not add aliases or modify global Git config during implementation.
  - `spec.md`: do not edit during design/implementation unless requirements change and the workflow returns to discussion/check.
  - `problems.md`: only update if a design/implementation issue is discovered that must be recorded.

## Acceptance Criteria In Implementation Terms

- Criterion: `git pr` dispatches to `git-pr`.
  - Implementation expectation: `git-pr` has executable bit and can be placed in a temporary `PATH`; tests invoke `git pr` rather than only `./git-pr`.

- Criterion: successful lookup prints a pure PR URL.
  - Implementation expectation: mocked or real remote refs include exactly one `refs/pull/<N>/head` row whose SHA equals the configured upstream branch tip; stdout is exactly `https://github.com/OWNER/REPO/pull/<N>`.

- Criterion: stale local branch uses upstream tip.
  - Implementation expectation: fixture local `HEAD` differs from upstream SHA; command still uses remote upstream SHA and returns the PR for that SHA.

- Criterion: upstream-only behavior.
  - Implementation expectation: no upstream config causes failure even if `origin/<current-branch>` exists or could be guessed.

- Criterion: no `gh` dependency.
  - Implementation expectation: tests run with a `PATH` that contains `git`, `git-pr`, `git-url`, and shell tools but no `gh`; command still works.

- Criterion: `git-url` is URL normalization source.
  - Implementation expectation: production command calls `git url <remote>` or `git-url <remote>` to get base URL; it does not reimplement SSH/HTTPS remote URL conversion.

- Criterion: read-only behavior.
  - Implementation expectation: running `git pr` does not change `git status --short`, remotes, branch config, files, commits, or global config.

## Task Breakdown

- [ ] Task: Add production executable `git-pr`.
  - Files: `git-pr`
  - Depends on: approved `design.md`
  - Validation: `chmod +x git-pr`; `PATH=$PWD:$PATH git pr` dispatch smoke test.

- [ ] Task: Implement CLI guardrails and repo/branch discovery.
  - Files: `git-pr`
  - Depends on: production executable skeleton
  - Validation: outside-repo, detached-HEAD, and extra-argument tests produce non-zero exit, empty stdout, useful stderr.

- [ ] Task: Implement upstream-only remote/merge discovery.
  - Files: `git-pr`
  - Depends on: branch discovery
  - Validation: branch without upstream fails; branch with upstream extracts remote and `refs/heads/<branch>` merge ref; no `origin/<branch>` fallback exists.

- [ ] Task: Implement remote ref lookup and PR-number extraction.
  - Files: `git-pr`
  - Depends on: upstream discovery
  - Validation: fixture/mocked remote output covers success, no match, ambiguous matches, missing upstream branch, and `refs/pull/<N>/head` parsing.

- [ ] Task: Integrate `git-url` for base URL and GitHub-only validation.
  - Files: `git-pr`
  - Depends on: PR-number extraction
  - Validation: success case assembles `<git-url-base>/pull/<number>`; non-GitHub base URL fails unsupported-host; missing/failing `git-url` fails clearly.

- [ ] Task: Add test script/fixtures.
  - Files: `test_git_pr.sh` or `tests/git-pr.bash`
  - Depends on: implementation behavior surfaces
  - Validation: test script passes locally without `gh`; uses temporary repositories and/or fake wrappers for deterministic `git ls-remote`/`git-url` behavior.

- [ ] Task: Update README after implementation.
  - Files: `README.md`
  - Depends on: command behavior finalized
  - Validation: README documents usage, install convention, dependencies, success output, failure modes, and known `refs/pull/*/head` caveat.

## Validation Strategy

- Automated checks:
  - `bash -n git-pr`
  - `shellcheck git-pr` if `shellcheck` is already installed; do not install it without approval.
  - `./test_git_pr.sh` or equivalent test runner.
  - `git diff --check`
- Manual checks:
  - Run `PATH=/home/mrg/git-pr:$PATH git pr` in a controlled fixture repo.
  - If a suitable GitHub repo with a known PR is available, run one live smoke test against it; otherwise keep live GitHub validation as blocked/non-required and rely on deterministic fixtures.
- Verifier checkpoints source:
  - `/home/mrg/git-pr/checkpoints.md`.
  - The verifier should prioritize real Git command dispatch and temporary repositories. Mocking is acceptable for `git ls-remote` and `git-url` edge cases because live GitHub PR refs require external network state and known repositories.

## Risks, Tradeoffs, And Assumptions

- Risk: `git-url` runtime dependency may be missing on another machine.
  - Tradeoff: requiring `git-url` on `PATH` avoids duplicating URL normalization logic and matches the user's explicit preference.
  - Assumption: target environment will install `git-url` alongside or before `git-pr`.
  - Rollback / recovery note: fail clearly; user can install `git-url` or later approve a bundled shared library/helper extraction.

- Risk: `refs/pull/*/head` lookup only matches exact PR head refs.
  - Tradeoff: this is simple, no-`gh`, no GitHub API, and aligns with the supplied `prid` alias, but it will not find squash-merged commits or arbitrary historical SHAs.
  - Assumption: v1 is intended for current branch to current PR lookup, not archaeology.
  - Rollback / recovery note: future design can add an opt-in GitHub API fallback such as commits-to-pulls lookup.

- Risk: branch names may contain slashes or unusual characters.
  - Tradeoff: using Git config `branch.<branch>.merge` avoids parsing `origin/foo/bar` strings and preserves slashes.
  - Assumption: upstream merge refs are normal branch refs under `refs/heads/`.
  - Rollback / recovery note: unsupported upstream ref shapes fail clearly and can be added later if needed.

- Risk: mocked tests can drift from real GitHub behavior.
  - Tradeoff: deterministic tests are necessary because live PR refs require external state and credentials/network.
  - Assumption: at least one optional manual/live test can be performed later when a suitable GitHub repo/PR exists.
  - Rollback / recovery note: verifier can mark live GitHub validation blocked while still passing deterministic behavior gates.
