---
name: ship
description: Open a pull request back to the branch the work came from (main, prototype, dev...), watch its checks and preview deploys, fix real failures, and merge when asked. Use when the user says "ship it", "open a PR", "push it", or "merge it".
---

# Ship

Every change goes through a pull request. Push directly to `main` or any
other long-lived branch only when the user explicitly says so in this request
("push straight to main"), or when the repo has no GitHub remote.

## 1. Ready check

- The change is committed on a task branch (`feat/...`, `fix/...`). If the
  work is sitting on a long-lived branch, move it to a new task branch first.
  Leave unrelated changes out.
- The checks pass on the final commit.

## 2. Find the target branch

The PR goes back to the branch the work started from, which is not always
`main`.

- **The user named one** ("PR into prototype"): use it.
- **Recorded base:** `git config branch.<branch>.lzbase` (set by `lz-build`).
- **Otherwise:** find the long-lived branches (`main`, `prototype`, `dev`, ...)
  and pick the one whose `git merge-base` with this branch is newest. If more
  than one fits, ask, with your best guess first.

Never open a PR from one long-lived branch into another (`prototype` into
`main`) unless the user names both. State the target before acting: "Opening
a PR from `feat/x` into `prototype`."

## 3. Open the PR

1. `git fetch`. If the target moved on, rebase onto it and re-run the checks.
2. Push the task branch (`--force-with-lease` only if you rebased it).
3. If a PR for this branch already exists, update it. Otherwise open a real
   one (not a draft): `gh pr create --base <target>`.
   - **Title:** short, imperative, plain English, about why it matters.
   - **Description:** the problem in plain words first, then the fix in a
     line or two, then "How I tested it". No list of every file changed.
   - No AI attribution. Check the title and description for secrets.

## 4. Watch checks and deploys

- **In T3 Code:** handle anything already failing, then call
  `watch_pull_request` and end your turn. Call `unwatch_pull_request` before
  asking the user anything or handing back.
- **Elsewhere:** `gh pr checks <pr> --watch --fail-fast`. Never write your own
  sleep loop.

Deploy platforms (Vercel, Railway, Render, Netlify, ...) report to GitHub as
checks, deployments or bot comments. Read them all:

- `gh pr checks <pr>` for checks and their links
- `gh api repos/<owner>/<repo>/deployments?sha=<head-sha>`, then each
  deployment's `statuses`, for preview URLs (`environment_url`)
- bot comments on the PR for preview links

When something fails, find out why before changing code. Use the failing
check's logs (`gh run view <id> --log-failed` for GitHub Actions), or the
platform's own CLI or tools if you have them (`vercel`, `railway`, `render`).
Separate real failures from flakes. Fix real ones on the task branch, prove
the fix, push, and keep watching. If the fixes start growing the PR a lot,
stop and ask.

When everything is green, report:

- PR link
- each check, and whether it passed
- preview URLs for every platform
- anything you fixed along the way

Then offer to merge.

## 5. Merge (only when the user says "merge it")

- The checks are green on the latest commit, no review is requesting
  changes, and the branch is up to date with the target. If it's behind,
  rebase, re-run the checks and watch again.
- Merge with the method the repo uses (`gh pr merge --squash`, `--merge` or
  `--rebase`; match recent history). Never use `--admin` or bypass branch
  protection.
- Afterwards, check out the target and pull, then offer to delete the task
  branch and its worktree. Report the merge commit, plus the production
  deploy status if the target deploys.

Never force-push a long-lived branch.
