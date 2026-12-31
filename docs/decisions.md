# Decisions

## 2026-12-31: Overview skill plus a plain-language rule
**Problem:** With several T3 Code chats running, I kept opening each one to ask what's done, what's next, and to put it more simply.
**Options:** A, a new `overview` skill plus a plain-language rule in `global/AGENTS.md`: cheap and fast, but chats may drift back to jargon. B, fold the overview into `settle-chats`: one fewer skill, but asking for status could hide or create chats unexpectedly. C, A plus an agent that rewrites every reply: more consistent, but slower, costs more tokens, and can drop caveats.
**Chose:** A, because it fixes the problem without extra cost or delay. Codex gave the same recommendation.
**Trade-off:** No guarantee every reply is plain. Revisit C if the rule isn't enough.

## 2026-12-31: Overview can pass answers to other chats
**Problem:** Answering questions meant jumping between chats.
**Options:** A, number the waiting questions and pass on answers with `t3_thread_send`, only when I clearly give one: saves switching, but a wrong relay can steer a chat. B, links only: safest, but keeps the friction.
**Chose:** A, with checks: re-read the chat before sending, send my words as given, and point me to the chat for approval prompts a message can't clear.
**Trade-off:** Some risk that a relayed answer lands on a stale question; the re-read reduces it.

## 2026-12-31: Overview covers the current project by default
**Problem:** The overview could cover one project or all of them.
**Options:** A, current project, all projects on request: short and focused. B, always all projects: one view, but long and mixed.
**Chose:** A (recommendation, as I didn't pick one).
**Trade-off:** Work in other projects needs "all projects" to show up.
