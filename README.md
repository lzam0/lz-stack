# LZ Stack

My development setup for [Claude Code](https://docs.anthropic.com/en/docs/claude-code)
and [Codex](https://github.com/openai/codex): one set of skills and one set of
global instructions, shared by both tools. Built for one developer with two
AI providers, not a team with a model council.

## Skills

| Say | Skill | What it does |
|---|---|---|
| "build X", "fix X", "lz build" | [`lz-build`](skills/lz-build/SKILL.md) | Plans if the change is big or risky, builds it with tests, proves it, gets a second opinion, commits |
| "second opinion" | [`second-opinion`](skills/second-opinion/SKILL.md) | The other provider reviews the change (Codex reviews Claude, Claude reviews Codex), in a loop until clean |
| "catch me up" | [`catch-up`](skills/catch-up/SKILL.md) | Where an old project stands, what changed, and what to do next |
| "set up agents", "write AGENTS.md" | [`agent-docs`](skills/agent-docs/SKILL.md) | Writes a project's `AGENTS.md`, plus a `CLAUDE.md` that imports it |
| "ship it", "open a PR", "merge it" | [`ship`](skills/ship/SKILL.md) | Opens a PR back to the branch the work came from (`main`, `prototype`, ...), watches checks and preview deploys (Vercel, Railway, Render, ...), fixes real failures, and merges when told |

[`global/AGENTS.md`](global/AGENTS.md) holds the rules that apply
everywhere: how I like work done, git rules (no AI attribution in commits or
PRs), and when to ask first (risky changes, anything that costs money).

## The flow

```mermaid
flowchart LR
    A([build X]) --> B{big or risky?}
    B -->|yes| P[plan] --> OK{{my OK}} --> C
    B -->|no| C[build + tests]
    C --> D[prove: checks, localhost]
    D --> E[second opinion<br/>from the other provider]
    E -->|real bugs| C
    E -->|clean| F[commit]
    F --> G[ship: PR into the branch<br/>the work came from]
    G --> H[watch checks + previews,<br/>fix real failures]
    H --> I{{my OK}} --> J([merge])
```

Run it from either tool. The reviewer is always whichever provider you aren't
using. In [T3 Code](https://github.com/pingdotgg/t3code) the review goes to
the other provider as a delegated task. Anywhere else it runs the other CLI
in read-only mode (`codex exec -s read-only` or `claude -p --permission-mode plan`).

## Install

```bash
git clone https://github.com/lzam0/lz-stack ~/Developer/lz-stack
~/Developer/lz-stack/install.sh
```

The installer symlinks everything, so editing a file in this repo updates
both tools immediately. It:

- links each skill into `~/.claude/skills/` (Claude Code) and
  `~/.agents/skills/` (Codex)
- links `global/AGENTS.md` to `~/.codex/AGENTS.md` and adds an `@` import of it
  to `~/.claude/CLAUDE.md`
- installs the [destructive-command guard](hooks/destructive-guard.py) as a
  Claude Code `PreToolUse` hook. It denies catastrophic commands
  (`rm -rf ~`, force-pushing main) and asks before risky ones (`git reset
  --hard`, `DROP TABLE`). Skip it with `--no-hook`.

Anything it replaces goes to `~/.lz-stack-backups/`. Run it again any time.
If you move the repo, re-run it so the links follow.
`./install.sh --uninstall` removes everything it installed.

## Layout

```
global/AGENTS.md          rules for every project, both tools
skills/<name>/SKILL.md    one folder per skill (Agent Skills format)
hooks/destructive-guard.py
install.sh
```

## Principles

- **Small skills you call by name**, not fixed agent personas. Each tool
  decides when to use subagents.
- **Prove it, don't claim it.** Checks run for real, and UI gets looked at,
  at phone and desktop widths.
- **Never weaken a gate.** Tests, assertions, lint rules and type checks
  don't get loosened to go green.
- **Two providers, one reviewer.** A different model catches different bugs.
- **Personal settings live in `global/AGENTS.md`**, so the skills stay
  generic.

## History

`v1` (git tag) was a four-agent Claude-only pipeline: orchestrator, planner,
implementer and reviewer, with handoff files and state. v2 replaces it with
the skills above, keeping its best rules: plan gates, proof for every change,
evidence-backed review findings, and no weakened gates.

## Credits

The destructive-command guard and the review evidence rules are adapted from
ideas in [garrytan/gstack](https://github.com/garrytan/gstack) (MIT). The
skill-per-phrase style and cross-provider review loop were inspired by
[t3dotgg/tstack](https://github.com/t3dotgg/tstack) (MIT). Everything here is
written from scratch.

## License

MIT
