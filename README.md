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

Current scope is intentionally narrow:

- GitHub Pull Requests and GitLab Merge Requests.
- Current repository and current branch.
- Remote selection defaults to `origin`; a different remote can be supplied as the single positional argument.
- Platform detection is based on the base URL returned by `git url <remote>`, not on the remote name.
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

Directly generate the create PR/MR URL:

```sh
git pr -c
# or git pr --create
# or git pr -c gitlab
```

Assemble a PR/MR URL directly from a number, without contacting the remote:

```sh
git pr 123
# https://github.com/OWNER/REPO/pull/123

git pr gitlab 456
# https://gitlab.example.com/OWNER/REPO/-/merge_requests/456
```

The positional arguments are order-independent: any all-digit token is treated
as the PR/MR number, any other token as the remote name.

On success, stdout contains exactly one URL:

```text
https://github.com/OWNER/REPO/pull/123
```

or for GitLab:

```text
https://gitlab.example.com/OWNER/REPO/-/merge_requests/456
```

Diagnostics and errors go to stderr. Failures exit non-zero (if no PR/MR is found, the create PR/MR URL is output to stdout while the diagnostic goes to stderr).

## How it works

1. Reads the current branch.
2. Chooses a remote: `origin` by default, or the remote supplied on the command line.
3. Verifies that selected remote exists.
4. Uses `git url <remote>` from the existing `git-url` helper to get the repository web URL.
5. Detects the hosting style from that base URL:
   - GitHub URLs use `refs/pull/*/head` and print `<repo-url>/pull/<number>`.
   - GitLab URLs (`https://gitlab.com/...`) and the mapped self-host GitLab placeholder `https://this_is_my_own_special.rule...` use `refs/merge-requests/*/head` and print `<repo-url>/-/merge_requests/<iid>`.
6. If `-c` or `--create` is specified, outputs the create PR/MR URL directly and exits 0.
7. Uses one `git ls-remote <remote> refs/heads/<current-branch> <request-ref-pattern>` call to read the selected remote branch tip and request refs.
8. Matches request refs whose SHA equals the selected remote branch tip.
9. Prints the matching PR/MR URL. If no matching PR/MR is found, prints the create PR/MR URL to stdout and exits non-zero with an error on stderr.

## Supported hosts

`git-pr` supports these normalized base URL shapes in v1:

- `https://github.com/...` -> GitHub PRs.
- `https://gitlab.com/...` -> GitLab MRs.
- `https://this_is_my_own_special.rule...` -> explicitly mapped self-hosted GitLab placeholder.

The remote name does not decide the platform. For example, a remote named `gitlab` still fails if `git url gitlab` returns an unsupported base URL.

## Requirements

- `bash`
- `git`
- `git-url` installed on `PATH`
- Read access to the selected remote

`gh` and `glab` are not required and are not used.

## Known limitations

- v1 supports GitHub and GitLab-style refs only.
- v1 accepts one positional remote selector and one positional PR/MR number, but not `--remote`, branch, or SHA arguments.
- A remote name consisting solely of digits cannot be selected positionally; it would be interpreted as a PR/MR number.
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
- `review.md` — review evidence.
- `verification.md` — validation evidence.
