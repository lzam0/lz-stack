---
name: agent-docs
description: Write or refresh a project's AGENTS.md (read by Codex and Claude Code) plus a CLAUDE.md that imports it. Use when asked to create or update AGENTS.md, agent.md or CLAUDE.md, or to "set up agents" for a project.
---

# Agent Docs

One instructions file per project, shared by both tools: `AGENTS.md` holds
the content, and `CLAUDE.md` contains only `@AGENTS.md`.

## Investigate

Read the stack file and scripts, folder layout, test setup, deploy config
(`vercel.json`, SAM/CDK templates, workflows), env var *names* (from
`.env.example` or code; never values), and a few representative files for
conventions.

## Write AGENTS.md

Include only facts the code confirms, and keep it under about 150 lines:

- **What this is:** 1-2 lines.
- **Commands:** dev, lint, typecheck, test, build, db, deploy, with exact
  commands.
- **Where things live:** a table of "if you're changing X, it's in Y".
- **Conventions:** only the ones a newcomer would get wrong.
- **Gotchas:** things that have bitten before, required env vars, paid
  services.

Leave generated blocks (such as Next.js's `<!-- BEGIN:nextjs-agent-rules -->`)
intact. No generic advice ("write clean code").

## CLAUDE.md

If `CLAUDE.md` already has content, move anything unique into `AGENTS.md`
first, then replace it with `@AGENTS.md`. Show the user what moved.
