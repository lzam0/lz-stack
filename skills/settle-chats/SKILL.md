---
name: settle-chats
description: Tidy a project's T3 Code chats and open fresh ones for what's next. Reads every open chat, settles the finished ones, and starts one new chat per next task with a self-contained brief. Use when Leihl says "settle chats", "tidy my chats", "which chat should I use?", "I'm confused about my chats", or "create chats for what's next".
---

# Settle Chats

Goal: Leihl ends up with a short list of open chats, each with one clear job,
and every other chat settled. Uses the T3 Code tools (`t3_thread_*`,
`create_threads`). If they aren't available, say so and stop.

## 1. Read every open chat

- `t3_thread_list` for this project with `settled: false`.
- For each chat other than this one, `t3_thread_read` the last 3-4 messages.
  Note: its job, whether it's finished, open questions waiting on Leihl, PRs,
  branches and worktrees, and work promised but not started.
- Also check the repo: `git branch -vv`, `git worktree list`, open PRs, and any
  plan file (`docs/plans/`, `docs/decisions.md`) for logged next steps.

## 2. Work out what's next

Merge everything into one list of next tasks. For each one:

- **Drop it** if another chat or a logged decision already covers it.
- **Flag conflicts.** If an older chat asks a question a newer one has
  already answered, the newer answer wins. Say which question is out of date.
- **Keep open questions** that nobody has answered. Put each one in the brief
  of the chat where it matters, not in a chat of its own.

Aim for 1-4 tasks. Put the one Leihl should do first at the top.

## 3. Create the new chats

Use `create_threads` (one call, with a `clientRequestId`). For each chat:

- **Title:** a short action ("Plan rally detection").
- **Mode:** `plan` for features or experiments, `default` for shipping or
  housekeeping.
- **Prompt:** make it self-contained. The new chat can't see the old ones.
  Include:
  - which skill to use (`lz-build`, `ship`, ...)
  - the goal in one line
  - the current state with real numbers, paths, branch and PR names
  - decisions already made ("don't reopen")
  - open questions to ask Leihl
  - the project's privacy or safety rules that apply
  - "show a plan and wait for Leihl's OK" when it builds something

Never put secret values in a prompt.

## 4. Settle the old chats

`t3_thread_organize` with `action: settle` on each chat that is finished or
replaced by a new one.

- **Still running:** don't stop it. Leave it open and tell Leihl. If a new
  chat overlaps with it (for example, both would merge the same PRs), steer
  the new chat with `t3_thread_send` to wait and not touch that work.
- **Snoozed or pinned:** leave it alone. Leihl chose that.
- **Waiting on Leihl with an answer only that chat can use:** leave it open,
  or move the question into a new chat's brief and then settle it.
- **This chat:** settle it last, once everything else is done.

Settling hides a chat without deleting it, and it can be unsettled. Never
archive or delete a chat unless asked.

## 5. Report (readable in 30 seconds)

- **Use these chats:** each new or still-open chat, linked by its `link`,
  with one line on its job. Put the one to start with first.
- **Settled:** chat names in one line.
- **Left open:** any chat you didn't settle, and why.
- **Heads-up:** conflicts, out-of-date questions, or overlapping work.
