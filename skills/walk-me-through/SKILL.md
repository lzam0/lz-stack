---
name: walk-me-through
description: Explain a code change, feature or whole project to Leihl in plain terms, so he understands how it works and can talk about it in interviews. Use when he says "walk me through it", "explain this change", "how does this work?" or "explain this project".
---

# Walk Me Through

Read-only. The goal is understanding, not a code review.

## Scope

- **Default:** the latest change. That's the branch's diff against its base
  (`git config branch.<branch>.lzbase`, else the default branch), or the last
  commit if you're on a long-lived branch.
- **"this project":** the whole repo.
- **A named file or feature:** just that.

Read the code, plus `docs/decisions.md` and `AGENTS.md` if they exist.

## Explain, in this order

1. **In one sentence:** what it does, as you'd tell a non-technical friend.
2. **How it works:** follow one real action through the code step by step
   (e.g. "you tap Save, then ..."), naming each file with a `file:line`
   link. Add a small diagram if the flow has more than 3 or 4 steps.
3. **Why it's built this way:** the key decisions and their trade-offs. Use
   `docs/decisions.md` where it covers them. Where it doesn't, say the choice
   wasn't logged rather than inventing a reason.
4. **Concepts worth knowing:** 1-3 terms this code relies on (e.g. webhook,
   migration, optimistic update), each in plain words and tied to where it
   appears here.
5. **Interview prep:** 3-5 questions an interviewer might ask about this,
   each with a short first-person answer grounded in the actual code.
   Include one "what would you change, or how would it scale?" question.

Keep it accurate. Don't overstate what was built, and don't invent numbers.
If the user wants to talk about results, say what would need measuring.

End by offering to quiz them with 2 questions, so they can check they could
explain it themselves.
