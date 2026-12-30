---
name: catch-up
description: Get Leihl back up to speed on a project after time away. Use when asked to "catch me up", what state a project is in, what changed recently, or what to work on next.
---

# Catch Up

Read-only unless the user asks for changes.

## Gather

- `README`, `AGENTS.md`/`CLAUDE.md`, the stack file, and any plan or TODO
  files.
- `git log --oneline -20` with dates, `git status`, `git branch -vv`,
  `git worktree list`, and unpushed commits.
- If the repo is on GitHub: `gh pr list` and `gh issue list`. Skip quietly if
  not.
- If it's quick and free, run the checks (typecheck, tests) to see if the
  project still works. Ask before anything slow, or anything that deploys or
  costs money.

## Summarise (readable in 30 seconds)

- **What this is:** one sentence.
- **Where it's at:** what works, the last few things done (with dates), and
  any uncommitted work, unpushed commits, stale branches or worktrees.
- **Broken or risky:** failing checks, missing env setup, secrets in tracked
  files.
- **Next:** 1-3 suggested tasks, recommendation first.

Offer cleanup (stale branches, worktrees) as options. Don't do it unasked.
