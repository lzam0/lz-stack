---
name: second-opinion
description: Have the other AI provider review a code change and loop until it is clean. Codex reviews Claude's work and Claude reviews Codex's. Use when the user says "second opinion", "get it reviewed", or "have Codex/Claude check this", or when lz-build reaches its review step.
---

# Second Opinion

One reviewer: whichever provider you are not. A different model catches
different bugs.

## Pick the reviewer

- If you are Claude, the reviewer is Codex (OpenAI's strongest available
  model). If you are Codex, the reviewer is Claude (the strongest available
  Opus).
- **In T3 Code:** delegate a read-only review task to the other provider.
- **Elsewhere:** run the other CLI from the repo root and read its output:
  - Codex: `codex exec -s read-only -C <repo> -o <tmpfile> "<brief>"`
  - Claude: `claude -p --permission-mode plan "<brief>" > <tmpfile>`
- If the other CLI is missing or not signed in, use a fresh subagent of your
  own model, and say the review was not cross-provider.

## Before sending

Run the checks. Find the base: `git merge-base HEAD origin/<default-branch>`
(or `HEAD` for uncommitted work only). Keep unrelated changes out of scope.

## Brief (round 1)

```
Review only. Do not edit files, commit, push, or start subagents.
Repo: <absolute path>
Diff: git diff <base> (plus untracked files in git status --short)
Goal: <1-2 sentences>
Out of scope: <...>
Checks run: <command: passed/failed>

Find real bugs: broken behaviour, broken callers, auth or data leaks,
injection, race conditions, exposed secrets, consumers missed when a type or
enum changed, unhandled errors. Read the surrounding code. For each finding
give file:line, how it is triggered, and the smallest fix. Skip style, rare
edge cases, and "add a test" unless you name the regression it would catch.

Reply format:
VERDICT: APPROVE or CHANGES
F1 [blocker|should|nit] file:line - issue. Trigger: ... Fix: ...
```

## Handle findings

Check every finding against the code yourself; the reviewer can be wrong.

- **Real:** make the smallest fix and prove it. Add a regression test for a
  blocker when practical.
- **Wrong:** note why, with evidence (file:line or command output).
- **Nit or out of scope:** list it as a follow-up and move on.

Re-run the checks after fixing.

## More rounds

Run another round only if a blocker or `should` is still open, or behaviour
code changed after the last review. Send the original brief, what you fixed
or disputed, and the diff since the last round. Ask the reviewer to mark each
old finding `resolved` or `still open`.

Stop after 3 rounds (5 for auth, payments or data-loss risk). If review fixes
start to grow the change a lot, stop and ask the user. Running out of rounds
is not an approval: summarise both sides and let the user decide.

## Report

Say which reviewer you used, how many rounds, what you fixed, and what you
declined and why. Keep this in the chat, never in commits or PR text.
