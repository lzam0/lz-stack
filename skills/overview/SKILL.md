---
name: overview
description: One-screen, plain-language overview of every open T3 Code chat in a project, with what each is doing and the questions waiting on Leihl. Leihl can answer those questions here and have each answer passed to the right chat. Use when Leihl says "overview", "status", "what's going on?", "what's running?", "what needs me?", "where are we?", or answers a numbered question from an earlier overview ("send 1A", "explain 2").
---

# Overview

Goal: Leihl sees everything going on in one screen, in plain words, and can
answer every waiting question without opening other chats. Uses the T3 Code
tools (`t3_thread_list`, `t3_thread_read`, `t3_thread_send`). If they aren't
available, say so and stop.

Read-only, except for passing on answers Leihl clearly gives (step 4). Never
settle, create, stop or restart chats here: that's `settle-chats`.

## 1. Read the chats

- `t3_thread_list` for the current project with `settled: false`. Cover all
  projects only when Leihl asks ("all projects").
- Skip this chat. Skip snoozed chats, but list them in one line at the end.
- For each chat, `t3_thread_read` the last 3-4 messages. Also look at the
  thread's `status`, `pendingRequestCount`, branch and linked PR.
- Note for each chat: its job, where it's at, and who it's waiting on:
  - **Leihl:** an open question, a plan to approve, a manual step (labelling,
    a setting to switch on), or "say ship". A finished chat can still be
    waiting on Leihl.
  - **Something else:** a running job, checks, another chat, a timer. Give
    the expected time if the chat said one.
  - **Nothing:** done, nothing left.
- If an older chat asks something a newer chat already answered, drop the
  question and say so under Heads-up.

## 2. Write the overview

Plain words, short lines, one screen. Lead with what needs Leihl. Use each
chat's `link` verbatim. Explain a technical term in a few words the first
time it comes up, or leave it out.

```markdown
**<Project> · <time> · <N> chats · <M> need you**

**Needs you**
1. <chat link>: <the question, in one plain line>
   A. <option> (recommended): <main pro or con>
   B. <option>: <main pro or con>
2. <chat link>: <a manual step, with roughly how long it takes>

**Running**
- <chat link>: <what it's doing>. <when it expects to finish, or what it's waiting for>

**Done**
- <chat link>: <result in one line>

**Do next:** <the one thing to do first, and why>

Say "send 1A", "explain 2", or "more on <chat>".
```

- Number every item under **Needs you**. For questions with options, letter
  the options the way the chat gave them, recommendation first.
- Leave out empty sections.
- Keep failed checks, risks and blockers visible. Plain doesn't mean hiding
  bad news.
- If nothing needs Leihl, say so in the first line.

## 3. Follow-ups

- **"Explain 2" / "more on <chat>":** read more of that chat and explain it
  in plain terms: what it's for, what happened, what the choice means.
  Answer here. Don't send anything to the chat.
- **"Refresh":** run steps 1-2 again.

## 4. Pass on Leihl's answers

Only when Leihl clearly gives an answer ("send 1A", "tell the rally chat to
use speed", "approve 2"). Talking about a question isn't an answer. If it's
unclear which question or what the answer is, ask first.

For each answer:

1. Re-read the end of the target chat. If the question was already answered
   or is no longer relevant, don't send. Tell Leihl.
2. Send with `t3_thread_send`: Leihl's decision, in their words, with any
   conditions they added, and say it came from the overview chat. Don't add
   instructions Leihl didn't give.
3. If the chat is waiting on an approval prompt or a structured question
   (`pendingRequestCount` > 0), a message may not clear it. Give Leihl the
   chat link to answer there.

Then report in one line per answer: sent or not, with the chat link.
