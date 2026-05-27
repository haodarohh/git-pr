# problems.md

## Clarify?

- [x] Problem: What should happen when multiple PR refs match the same upstream branch tip SHA?
  - Why it matters: A silent choice could return the wrong PR link in edge cases such as duplicated refs, reopened PRs, or unusual fork/branch states.
  - Resolution: Treat multiple matches as ambiguous; fail non-zero with a clear diagnostic instead of choosing silently.
  - Status: resolved by sdd-check default.
  - Resolution promoted to `spec.md`: yes.

## Spec Problems

- [x] Problem: Exact remote branch SHA source.
  - Evidence: User clarified that v1 should not accept explicit SHA input; when `git-pr` needs a SHA, it should use the current branch's remote branch because the local branch may be stale. A fallback such as `origin/<current-branch>` would guess and could hide missing/upstream misconfiguration.
  - Resolution: Use the current branch's configured upstream (`@{u}`) only. If no upstream is configured, fail clearly instead of falling back.
  - Status: resolved.

- [x] Problem: Spec wording still mentioned a default remote and local-only fallback.
  - Evidence: `spec.md` previously said to detect owner/repo from the default remote and mentioned a possible local-only/query-link fallback, which conflicted with the later upstream-only decision and `refs/pull/*/head` lookup.
  - Resolution: `spec.md` now says to use configured upstream (`@{u}`), derive its remote/branch, and perform read-only remote ref lookup.
  - Status: resolved during sdd-check.

## Environment TBD

- [x] Environment check needed: Confirm required local CLI tools.
  - Command/check: `command -v git`, `git --version`, `command -v git-url`, `command -v curl`, `curl --version`, `command -v gh`.
  - Result: `git` exists at `/home/linuxbrew/.linuxbrew/bin/git` version `2.54.0`; `git-url` exists at `/usr/local/bin/git-url`; `curl` exists at `/home/linuxbrew/.linuxbrew/bin/curl` version `8.20.0`; `gh` is absent and intentionally disallowed.
  - Blocking if missing: no blocker for design.
  - Status: resolved.

- [x] Environment check needed: Confirm `git-url` smoke test.
  - Command/check: `git -C /home/mrg/dotfiles url`.
  - Result: returned `https://mrgnas.ddns.net:10443/ggg77599/dotfiles`.
  - Blocking if missing: no blocker for design.
  - Status: resolved.

- [ ] Environment check needed: Confirm remote branch and GitHub `refs/pull/*/head` visibility for target repositories.
  - Command/check: `git ls-remote <remote> 'refs/heads/<upstream-branch>' 'refs/pull/*/head'` in a GitHub repository with known PRs.
  - Blocking if missing: not blocking design; this belongs in design/implementation validation fixtures because `/home/mrg/git-pr` is a new local repo with no commits/upstream yet.
  - Required tools/services: Git and network access to GitHub; must not require `gh`.
  - Install/mock/degrade decision needed: no install expected; design should document limitations and provide test fixtures/mocks.
  - Status: open, non-blocking for design.

- [ ] Environment check needed: Confirm `git-url` dependency/install contract for the final `git-pr` executable.
  - Command/check: `command -v git-url` found `/usr/local/bin/git-url`; final packaging still needs a design choice.
  - Blocking if missing: not blocking design; design must specify whether `git-pr` requires `git-url` on `PATH` or locates it via install layout.
  - Required tools/services: Git and existing `git-url` helper.
  - Install/mock/degrade decision needed: yes, for packaging/install documentation.
  - Status: open, non-blocking for design.

- [ ] Environment check needed: Confirm installation target for the final `git-pr` executable.
  - Command/check: ask user or inspect dotfiles conventions during design.
  - Blocking if missing: not blocking design; source design can proceed, but final user-level install path must be decided before implementation/install.
  - Required tools/services: writable directory on `PATH` or dotfiles-managed script location.
  - Install/mock/degrade decision needed: yes.
  - Status: open, non-blocking for design.

## Risks / Trade-offs

- [ ] Risk: Reusing `git-url` creates a runtime dependency between helpers.
  - Impact: `git-pr` may fail if `git-url` is not installed, not on `PATH`, or changes behavior incompatibly.
  - Mitigation: design should define a clear dependency check/error and consider installing/documenting both helpers together.
  - Owner: designer/implementer.

- [ ] Risk: Remote ref lookup may not expose all PR relationships.
  - Impact: `git pr` only finds PRs whose `refs/pull/*/head` SHA equals the configured upstream branch tip. It will not find squash-merged commits on the default branch or arbitrary historical SHAs.
  - Mitigation: document the caveat clearly; possible future fallback is GitHub commits/<sha>/pulls API, but that is not in the no-`gh` minimal path unless explicitly designed.
  - Owner: designer.

- [ ] Risk: Shell parsing bugs around upstream refs, remote URLs, branch names, and special characters.
  - Impact: wrong URLs, failed lookups, or unsafe command behavior.
  - Mitigation: quote variables, avoid substring remote checks from older `git-url` where possible, and add fixture tests.
  - Owner: implementer/reviewer.

## Resolved Problems

- [x] Problem: Initial hosting scope.
  - Resolution: User explicitly said to focus on GitHub first.
  - Promoted to `spec.md`: yes.

- [x] Problem: Whether this is a Git subcommand or standalone helper.
  - Resolution: User explicitly wants a Git command; spec uses executable convention `git-pr` invoked as `git pr`.
  - Promoted to `spec.md`: yes.

- [x] Problem: Output format.
  - Resolution: User confirmed stdout should remain a pure URL.
  - Promoted to `spec.md`: yes.

- [x] Problem: No matching PR behavior.
  - Resolution: User accepted the proposed behavior: exit non-zero and print a clear diagnostic.
  - Promoted to `spec.md`: yes.

- [x] Problem: GitHub CLI dependency.
  - Resolution: User explicitly said not to depend on `gh`.
  - Promoted to `spec.md`: yes.

- [x] Problem: URL generation duplication.
  - Resolution: User wants `git-pr` to reuse `git-url` for URL generation/normalization instead of duplicating that code.
  - Promoted to `spec.md`: yes.

- [x] Problem: Missing `prid` reference.
  - Resolution: User supplied the alias. It resolves `${1:-HEAD}` to a SHA, uses `git ls-remote origin 'refs/pull/*/head'`, matches the SHA, extracts PR numbers from matching refs, and has the caveat that squash-merged commits do not match.
  - Promoted to `spec.md`: yes.

- [x] Problem: Initial PR-number lookup strategy.
  - Resolution: Use the supplied `prid` behavior as the initial non-`gh` lookup foundation, then combine the resulting PR number with the repository web URL from `git-url`.
  - Promoted to `spec.md`: yes.

- [x] Problem: Whether v1 should accept an explicit SHA argument.
  - Resolution: User explicitly rejected SHA input; they do not want to copy/paste SHAs.
  - Promoted to `spec.md`: yes.

- [x] Problem: Whether PR lookup should use local `HEAD`.
  - Resolution: User clarified the lookup SHA should come from the current branch's configured upstream remote branch because the local branch may not be updated.
  - Promoted to `spec.md`: yes.

## SDD Check Result

- Verdict: READY_WITH_NOTES.
- Checked at: 2026-05-27 current session.
- Spec clarity: pass.
- Problems readiness: pass; remaining open items are non-blocking design/packaging/validation notes.
- Environment readiness: pass for design; implementation validation still needs a GitHub repo/fixture with a known PR ref.
- Notes accepted before design?: yes; user requested `sdd-design`.
