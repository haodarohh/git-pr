# git-pr

`git-pr` is a small Git subcommand for printing the GitHub Pull Request URL for the current branch.

## Goal

Run it inside a Git repository and get the matching PR link back:

```sh
git pr
# https://github.com/OWNER/REPO/pull/123
```

Initial scope is intentionally narrow:

- GitHub only.
- Current repository and current branch by default.
- Return only the PR URL on stdout so it is easy to copy or pipe.
- Behave like a normal `git-*` executable so Git can invoke it as `git pr`.
- Reuse the existing `git url`/`git-url` helper for repository URL normalization instead of duplicating that logic.
- Use the old `git prid` idea as the initial PR-number lookup, but resolve the current branch's configured upstream branch tip first so local stale branches still work.

## Usage

```sh
git pr
```

On success, stdout contains exactly one URL:

```text
https://github.com/OWNER/REPO/pull/123
```

Diagnostics and errors go to stderr. Failures exit non-zero and leave stdout empty.

## How it works

1. Reads the current branch.
2. Reads the branch's configured upstream (`@{u}`) from Git config.
3. Fails if there is no upstream; it does not guess `origin/<branch>`.
4. Uses `git ls-remote <remote> <upstream-ref>` to get the upstream branch tip SHA.
5. Uses `git ls-remote <remote> 'refs/pull/*/head'` to find the matching GitHub PR head ref.
6. Uses `git url <remote>` from the existing `git-url` helper to get the repository web URL.
7. Prints `<repo-url>/pull/<number>`.

## Requirements

- `bash`
- `git`
- `git-url` installed on `PATH`
- Read access to the configured upstream remote

`gh` is not required and is not used.

## Known limitations

- v1 supports GitHub only.
- v1 accepts no branch or SHA arguments.
- The lookup matches exact `refs/pull/*/head` SHAs. It is meant for "current branch to current PR" lookup, not for finding the PR behind an arbitrary historical or squash-merged commit.

## Development

Run the local checks:

```sh
bash -n git-pr
bash -n test_git_pr.sh
./test_git_pr.sh
git diff --check
```

## SDD artifacts

This project is being built with the local Spec Driven Development workflow:

- `spec.md` — current agreed requirements.
- `problems.md` — open questions, risks, and decisions.
- `design.md` — approved implementation design.
- `checkpoints.md` — verification checklist.
