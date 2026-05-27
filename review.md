# review.md

## Review Verdict

PASS

## Scope Reviewed

- `spec.md`
- `design.md`
- `checkpoints.md`
- `git-pr`
- `test_git_pr.sh`
- `README.md`
- Live GitHub PR smoke result for PR #1

## Spec Compliance Review

- PASS: `git-pr` is implemented as an executable Git subcommand target.
- PASS: v1 accepts no branch/SHA arguments and rejects extra positional args.
- PASS: lookup uses the current branch's configured upstream only; no `origin/<branch>` fallback is implemented.
- PASS: lookup uses upstream remote branch tip via `git ls-remote <remote> <merge-ref>`, not local `HEAD`.
- PASS: PR number lookup uses GitHub `refs/pull/*/head` refs in the `prid` style.
- PASS: success stdout is a pure PR URL.
- PASS: failures return non-zero with empty stdout and useful stderr diagnostics in tested cases.
- PASS: `gh` is not used.
- PASS: URL normalization is delegated to `git url <remote>` / `git-url` availability rather than reimplementing SSH/HTTPS remote parsing.
- PASS: implementation is read-only with respect to files, remotes, branches, commits, PRs, and global config.

## Design Compliance Review

- PASS: selected implementation is Bash with no new dependencies.
- PASS: runtime dependency contract is explicit: `git`, `git-url`, Bash, and standard shell tools.
- PASS: detached HEAD, missing upstream, unsupported upstream ref, missing upstream remote branch, non-GitHub base URL, no PR, and ambiguous PR cases are handled.
- PASS: tests use real Git repositories and bare remotes for deterministic `git ls-remote` behavior, with a fake `git-url` for URL normalization isolation.
- PASS: live GitHub smoke test now confirms the implementation returns the actual PR URL from the current branch/upstream.

## Live PR Review Evidence

Current repository state used for live smoke:

- Branch: `test/branch-1`
- Upstream: `origin/test/branch-1`
- Remote: `origin git@github.com:haodarohh/git-pr.git`
- Upstream SHA: `6aa3b4f9b3eb55ff9362098f49fb92f924578c60`
- Matching PR ref: `refs/pull/1/head`
- Command output: `https://github.com/haodarohh/git-pr/pull/1`

## Quality Review

- PASS: variables are quoted in command invocations and diagnostics.
- PASS: branch names with slashes are supported by reading `branch.<branch>.merge` rather than splitting `origin/foo/bar` text.
- PASS: comments/docs describe current behavior; no stale stacked comments found.
- PASS: ambiguity diagnostics format multiple PR numbers as comma-space separated.

## Notes / Residual Risks

- `git-pr` requires `git-url` on `PATH`; this is intentional per design. A future install step should place both helpers consistently.
- The `refs/pull/*/head` strategy intentionally does not find squash-merged historical commits or arbitrary SHA-to-PR relationships.

## Required Fixes

None.
