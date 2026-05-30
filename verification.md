# verification.md

## Verification Verdict

PASS

## Commands Run

```sh
bash -n git-pr
bash -n test_git_pr.sh
./test_git_pr.sh
git diff --check
git diff --name-only
```

## Evidence

- `bash -n git-pr`: pass.
- `bash -n test_git_pr.sh`: pass.
- `./test_git_pr.sh`: pass.

Deterministic test output summary:

```text
20 passed, 0 failed
```

Covered deterministic test cases:

- default origin GitHub lookup prints pure PR URL
- `--remote` option is rejected
- `-r` option is rejected
- multiple remote arguments are rejected
- `--remote=<remote>` option is rejected
- nested subdirectory execution works
- default remote is origin even when gitlab remote exists
- positional gitlab remote returns mapped GitLab MR URL
- remote name `gitlab` does not override unsupported base URL
- stale local branch resolves using remote branch tip
- missing selected remote fails clearly
- no matching PR fails clearly
- no matching GitLab MR fails clearly
- ambiguous matching PR refs fail clearly
- ambiguous matching GitLab MR refs fail clearly
- missing remote branch fails clearly
- missing `git-url` fails clearly
- outside Git repo fails clearly
- detached HEAD fails clearly
- remote lookup network/auth failure fails clearly

## Documentation Sync Evidence

This verification records the current approved behavior after synchronizing stale SDD artifacts:

```text
git pr              -> selected remote origin
git pr origin       -> selected remote origin
git pr gitlab       -> selected remote gitlab
git pr <remote>     -> selected remote <remote>
platform            -> derived from git url <remote> base URL
GitHub request refs -> refs/pull/*/head
GitLab request refs -> refs/merge-requests/*/head
```

The documentation uses the placeholder `https://this_is_my_own_special.rule...` for the approved self-hosted GitLab mapping and does not expose a private hostname.

## Checkpoint Mapping

- `git pr` recognized as Git subcommand: pass via deterministic tests.
- default `origin` GitHub PR lookup succeeds: pass.
- positional GitLab remote MR lookup succeeds: pass.
- selected remote controls lookup: pass.
- platform comes from `git url <remote>`, not remote name: pass.
- local stale branch uses selected remote branch tip: pass.
- `--remote`, `-r`, and `--remote=<remote>` rejected: pass.
- more than one positional argument rejected: pass.
- missing selected remote fails clearly: pass.
- no matching GitHub PR fails clearly: pass.
- no matching GitLab MR fails clearly: pass.
- ambiguous GitHub PR refs fail clearly: pass.
- ambiguous GitLab MR refs fail clearly: pass.
- missing selected remote branch fails clearly: pass.
- unsupported base URL rejected: pass.
- missing `git-url` fails clearly: pass.
- nested subdirectory execution works: pass.
- outside Git repo fails clearly: pass.
- detached HEAD fails clearly: pass.
- required local tools: pass for `git`, `git-url`, Bash, and standard shell tools in this environment.
- selected remote refs visible or mocked: pass via deterministic local bare-remote fixtures.
- `gh`/`glab` not required: pass; validation did not use them.
- `git-url` remains URL normalization source: pass by implementation behavior and tests.
- command is read-only: pass by implementation behavior and fixture tests.
- documentation-only sync does not modify `git-pr` or `test_git_pr.sh`: pass by diff path inspection.

## Additional Checks

- `git diff --check`: pass.
- Changed-path check: only README and SDD artifact files should be changed for this documentation sync.

## Notes / Blockers

No blockers.

Live real-remote validation is optional for this documentation-only sync. Deterministic tests validate the current behavior without requiring network state or provider CLI dependencies.
