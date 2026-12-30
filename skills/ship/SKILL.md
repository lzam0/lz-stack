---
name: ship
description: Push finished work, either straight to main or as a pull request, then check the deploy. Use when the user says "ship it", "push it", "push to main", "merge this" or "open a PR".
---

# Ship

## 1. Ready check

- The change is committed. Unrelated changes are left out.
- `git fetch`. If the branch is behind the default branch, rebase (or merge,
  if that's what the repo does) and re-run the checks.
- The checks pass on the final commit.

## 2. Pick the path

- **Push to main:** when the user asks for it, or the repo is solo with no
  branch protection and the user said "ship it". Merge the branch into
  `main`, push, then offer to delete the branch and worktree.
- **Pull request:** when the user asks for one, the repo has collaborators,
  or `main` is protected. Open a real PR (not a draft) with `gh pr create`:
  - Title: a short, imperative, plain-English description of why it matters.
  - Description: the problem in plain words first, then the fix in a line or
    two, then "How I tested it". No list of every file changed.

Never force-push `main`. Use `--force-with-lease` only on this task's own
branch after a rebase. No AI attribution in commits, PR titles or
descriptions. Check everything you post for secrets.

## 3. After pushing

If the repo deploys (Vercel, GitHub Actions), report the status when you can
see it (`gh pr checks`, `gh run list`, or the Vercel tools). Give the
commit or PR link.
