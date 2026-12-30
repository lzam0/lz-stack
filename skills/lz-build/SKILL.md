---
name: lz-build
description: Leihl's development flow for building a feature or fixing a bug in a code project. Use when asked to build, implement, add or fix something non-trivial in code, or when the user says "lz build". Not for questions, one-line edits or non-code work.
---

# LZ Build

Size the process to the task. A one-file fix skips the plan; a feature uses
every step.

## 1. Orient

- Read the project's `AGENTS.md` or `CLAUDE.md`, its stack file
  (`package.json`, `pyproject.toml`, ...), and the code the change touches.
- Find the check commands: lint, typecheck, test, build. If the project has no
  `AGENTS.md`, offer `agent-docs` at the end.
- Check `git status`. If there is uncommitted work you didn't make, ask before
  touching those files.

## 2. Plan (features and risky changes)

Plan first for a feature, or for anything touching auth, user data,
payments, migrations, infrastructure, deploys or paid services. Show in chat:

- **Goal:** one line.
- **Not doing:** what's out of scope this time.
- **Files:** what changes, and what's new.
- **Risks:** auth, user data, secrets, cost, breaking changes.
- **Proof:** how each goal will be proven: a test, a command, or "open
  localhost at phone width and check X".

Ask only what the code can't answer, with your recommended option first.
Wait for an OK before writing code.

## 3. Build

- Work on a branch named for the change (`feat/...`, `fix/...`), in a git
  worktree if the user asks or the main checkout has other work in progress.
  Work on `main` only if the user says so.
- Branch from the branch the user is on (it may be `prototype` or `dev`, not
  `main`), and record it so `ship` knows where the work goes back to:
  `git config branch.<new-branch>.lzbase <base>`. Tell the user which branch
  you started from.
- Follow the patterns already in the repo and reuse its helpers. Make the
  smallest change. Say why before adding a dependency.
- Write tests for logic you add or change (pure functions, API handlers, data
  access). For a bug fix, write a failing test first when practical, then fix
  it.
- When you add a value to an enum, status or union, update every place that
  switches on it, filters by it or displays it.

## 4. Prove

- Run every check command and report each one as passed or failed.
- For UI changes, run the dev server and check the page at about 390px and
  desktop widths, with a browser tool if you have one. Otherwise, tell the
  user exactly what to look at.
- Never weaken a test, assertion, lint rule or type check to get green. If
  one looks wrong, stop and ask.

## 5. Second opinion

For anything beyond a tiny, docs-only or obvious change, run `second-opinion`
before committing.

## 6. Commit and hand back

- Commit with a short, imperative, plain-English subject and no AI
  attribution.
- Report in a few lines: what changed, proof (checks and results), review
  outcome, anything not verified, and the next step. Offer `ship` to open a
  PR.
