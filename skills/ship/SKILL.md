---
name: ship
description: Push finished work back to the branch it came from (main, prototype, dev...), either directly or as a pull request, then check the deploy. Use when the user says "ship it", "push it", "push to main", "merge this" or "open a PR".
---

# Ship

## 1. Ready check

- The change is committed. Unrelated changes are left out.
- The checks pass on the final commit.

## 2. Find the target branch

Work ships back to the branch it started from, which is not always `main`.

- **The user named a branch** ("push to main", "ship to prototype"): use it.
- **On a task branch** (`feat/...`, `fix/...`): use the base recorded when it
  was created: `git config branch.<branch>.lzbase`. If none is recorded, find
  the long-lived branches (`main`, `prototype`, `dev`, ...) and pick the one
  whose `git merge-base` with this branch is newest. If more than one fits,
  ask, with your best guess first.
- **On a long-lived branch itself** (working directly on `prototype`):
  "ship it" means push that branch to its remote. Nothing gets merged.

Never merge one long-lived branch into another (`prototype` into `main`)
unless the user names both branches. Say the target out loud before acting:
"Merging `feat/x` into `prototype` and pushing."

## 3. Sync with the target

`git fetch`. If the target has moved on, rebase onto it (or merge, if that's
what the repo does) and re-run the checks.

## 4. Pick the path

- **Merge and push:** when the user asks for it, or the repo is solo with no
  branch protection and the user said "ship it". Merge the task branch into
  the target, push the target, then offer to delete the task branch and its
  worktree.
- **Pull request:** when the user asks for one, the repo has collaborators,
  or the target is protected. Open a real PR (not a draft) against the
  target with `gh pr create --base <target>`:
  - Title: a short, imperative, plain-English description of why it matters.
  - Description: the problem in plain words first, then the fix in a line or
    two, then "How I tested it". No list of every file changed.

Never force-push `main` or any other long-lived branch. Use
`--force-with-lease` only on this task's own branch after a rebase. No AI attribution in commits, PR titles or
descriptions. Check everything you post for secrets.

## 5. After pushing

If the repo deploys (Vercel, GitHub Actions), report the status when you can
see it (`gh pr checks`, `gh run list`, or the Vercel tools). Give the
commit or PR link.
