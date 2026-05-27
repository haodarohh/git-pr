# git-pr

`git-pr` is a small Git subcommand for printing the Pull/Merge Request URL for the current branch.

## Goal

Run it inside a Git repository and get the matching PR/MR link back:

```sh
git pr
# https://github.com/OWNER/REPO/pull/123

git pr gitlab
# https://gitlab.example.com/OWNER/REPO/-/merge_requests/456
```

Initial scope is intentionally narrow:

- GitHub Pull Requests and GitLab Merge Requests.
- Current repository and current branch by default.
- Remote selection defaults to `origin`; a different remote can be supplied as the single positional argument.
- Return only the PR/MR URL on stdout so it is easy to copy or pipe.
- Behave like a normal `git-*` executable so Git can invoke it as `git pr`.
- Reuse the existing `git url`/`git-url` helper for repository URL normalization instead of duplicating that logic.

## Usage

```sh
git pr
```

Equivalent to looking on `origin`:

```sh
git pr origin
```

Select another remote:

```sh
git pr gitlab
```

On success, stdout contains exactly one URL:

```text
https://github.com/OWNER/REPO/pull/123
```

or for GitLab:

```text
https://gitlab.example.com/OWNER/REPO/-/merge_requests/456
```

Diagnostics and errors go to stderr. Failures exit non-zero and leave stdout empty.

## How it works

1. Reads the current branch.
2. Chooses a remote: `origin` by default, or the remote supplied on the command line.
3. Uses `git url <remote>` from the existing `git-url` helper to get the repository web URL.
4. Detects the hosting style:
   - GitHub URLs use `refs/pull/*/head` and print `<repo-url>/pull/<number>`.
   - GitLab URLs (`https://gitlab.com/...`) and the mapped self-host `https://this_is_my_own_special.rule[:port]/...` use `refs/merge-requests/*/head` and print `<repo-url>/-/merge_requests/<iid>`.
5. Uses one `git ls-remote <remote> refs/heads/<current-branch> <request-ref-pattern>` call to read the selected remote branch tip and request refs.
6. Matches request refs whose SHA equals the selected remote branch tip.
7. Prints the matching PR/MR URL.

## Requirements

- `bash`
- `git`
- `git-url` installed on `PATH`
- Read access to the selected remote

`gh` is not required and is not used.

## Known limitations

- v1 supports GitHub and GitLab-style refs only.
- v1 accepts one positional remote selector, but not `--remote`, branch, or SHA arguments.
- Self-hosted GitLab support is currently mapped for `https://this_is_my_own_special.rule[:port]/...`; other self-hosted domains need an explicit mapping before they are treated as GitLab.
- The lookup matches exact request-head SHAs. It is meant for "current branch to current PR/MR" lookup, not for finding the request behind an arbitrary historical or squash-merged commit.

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
