# problems.md

## Clarify?

- [x] Problem: Should `git-pr` still use configured upstream to choose the remote/branch?
  - Why it matters: Earlier artifacts said the command should inspect `@{u}` and fail when no upstream exists. The later approved behavior is explicitly remote-selector based: `git pr` -> `origin`, `git pr gitlab` -> `gitlab`, `git pr <remote>` -> selected remote.
  - Resolution: Do not use upstream selection in v1. Use `origin` by default or the single positional remote argument, then look up `refs/heads/<current-branch>` on that selected remote.
  - Status: resolved by later user-approved behavior.
  - Resolution promoted to `spec.md`: yes.

- [x] Problem: How should platform be chosen when remote name and host disagree?
  - Why it matters: A remote name such as `gitlab` is not a reliable platform signal; a GitHub or unsupported URL could be attached to any remote name.
  - Resolution: Platform is determined only from the normalized base URL returned by `git url <remote>`.
  - Status: resolved.
  - Resolution promoted to `spec.md`: yes.

- [x] Problem: What should happen when multiple request refs match the same selected remote branch tip SHA?
  - Why it matters: A silent choice could return the wrong PR/MR link in edge cases such as duplicated refs, reopened requests, or unusual fork/branch states.
  - Resolution: Treat multiple matches as ambiguous; fail non-zero with a clear diagnostic instead of choosing silently.
  - Status: resolved by sdd-check default and preserved in implementation.
  - Resolution promoted to `spec.md`: yes.

## Spec Problems

- [x] Problem: Older spec/design/checkpoints referenced upstream-only behavior.
  - Evidence: Previous `spec.md`, `design.md`, and `checkpoints.md` described configured upstream (`@{u}`), missing-upstream errors, and GitHub-only support. The current `git-pr` implementation and tests use selected remote, GitHub/GitLab platform detection from `git url <remote>`, and current-branch-name lookup.
  - Resolution: Documentation artifacts were synchronized to the implemented and approved current behavior.
  - Status: resolved during documentation sync.

- [x] Problem: Initial hosting scope was GitHub only.
  - Evidence: The project originally focused on GitHub first, but later behavior supports GitLab MR refs and a self-hosted GitLab mapping placeholder.
  - Resolution: v1 scope now includes GitHub and GitLab-style refs, with explicit self-hosted mapping only.
  - Status: resolved.

- [x] Problem: Exact remote branch SHA source.
  - Evidence: The current behavior uses `git ls-remote <selected-remote> refs/heads/<current-branch> <request-ref-pattern>`.
  - Resolution: Source SHA is the selected remote's branch tip for the current branch name, not local `HEAD` and not configured upstream.
  - Status: resolved.

## Environment TBD

- [x] Environment check needed: Confirm required local CLI tools.
  - Command/check: `command -v git`, `git --version`, `command -v git-url`, `command -v gh`.
  - Result: `git` and `git-url` are available in the environment used during earlier verification; `gh` is absent and intentionally disallowed.
  - Blocking if missing: no blocker for current local verification.
  - Status: resolved.

- [x] Environment check needed: Confirm `git-url` smoke test.
  - Command/check: `git url <remote>` in relevant repositories/fixtures.
  - Result: implementation and tests route base URL construction through `git url <remote>` / fake `git-url` fixtures.
  - Blocking if missing: runtime would fail clearly with `git-url is required but unavailable on PATH`.
  - Status: resolved.

- [ ] Environment check needed: Confirm live remote refs for each real selected remote.
  - Command/check: `git ls-remote <remote> 'refs/heads/<current-branch>' '<platform-request-ref-pattern>'` in a repository with known PR/MR refs.
  - Blocking if missing: not blocking deterministic tests; live validation depends on the selected real remote and network/auth state.
  - Required tools/services: Git and read access to the selected remote.
  - Install/mock/degrade decision needed: no install expected; deterministic fixtures cover the behavior.
  - Status: open, non-blocking.

- [ ] Environment check needed: Confirm final install path for `git-pr` and `git-url` together.
  - Command/check: inspect or choose dotfiles/install convention.
  - Blocking if missing: not blocking source behavior; relevant for packaging/install documentation.
  - Required tools/services: writable directory on `PATH` or dotfiles-managed script location.
  - Install/mock/degrade decision needed: yes, before any install step.
  - Status: open, non-blocking.

## Risks / Trade-offs

- [ ] Risk: Reusing `git-url` creates a runtime dependency between helpers.
  - Impact: `git-pr` may fail if `git-url` is not installed, not on `PATH`, or changes behavior incompatibly.
  - Mitigation: fail clearly; document dependency; install both helpers consistently in any future install flow.
  - Owner: implementer/packager.

- [ ] Risk: Request-ref lookup may not expose all PR/MR relationships.
  - Impact: `git pr` only finds requests whose head ref SHA equals the selected remote branch tip. It will not find squash-merged commits or arbitrary historical SHAs.
  - Mitigation: document the caveat clearly; possible future fallback is provider API lookup, but that is outside the no-provider-CLI minimal path unless explicitly designed.
  - Owner: designer.

- [ ] Risk: Shell parsing bugs around branch names and refs.
  - Impact: wrong URLs, failed lookups, or unsafe command behavior.
  - Mitigation: quote variables, use full refs (`refs/heads/<branch>`), and keep fixture coverage for branch names with slashes and selected remotes.
  - Owner: implementer/reviewer.

- [ ] Risk: Platform detection requires explicit host mappings.
  - Impact: arbitrary self-hosted GitLab domains are not automatically supported.
  - Mitigation: add approved mappings deliberately, or design a future config-driven mapping mechanism.
  - Owner: designer/maintainer.

## Resolved Problems

- [x] Problem: Whether this is a Git subcommand or standalone helper.
  - Resolution: User wants a Git command; spec uses executable convention `git-pr` invoked as `git pr`.
  - Promoted to `spec.md`: yes.

- [x] Problem: Output format.
  - Resolution: Stdout remains a pure URL on success; diagnostics/errors go to stderr.
  - Promoted to `spec.md`: yes.

- [x] Problem: No matching request behavior.
  - Resolution: Exit non-zero and print a clear diagnostic.
  - Promoted to `spec.md`: yes.

- [x] Problem: Provider CLI dependencies.
  - Resolution: Do not depend on `gh` or `glab`.
  - Promoted to `spec.md`: yes.

- [x] Problem: URL generation duplication.
  - Resolution: Reuse `git-url` for URL generation/normalization instead of duplicating that code.
  - Promoted to `spec.md`: yes.

- [x] Problem: Initial PR-number lookup strategy.
  - Resolution: Use `git ls-remote` request refs inspired by `prid`, then combine the resulting request number with the repository web URL from `git-url`.
  - Promoted to `spec.md`: yes.

## SDD Check Result

- Verdict: READY.
- Checked at: documentation sync for current implementation behavior.
- Spec clarity: pass after replacing stale upstream-only design with selected-remote behavior.
- Problems readiness: pass; remaining open items are non-blocking packaging/live-validation notes.
- Environment readiness: pass for local deterministic validation; live validation remains dependent on selected real remotes.
