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
| "walk me through it" | [`walk-me-through`](skills/walk-me-through/SKILL.md) | Explains a change or project in plain terms: how it works, why it's built that way, and interview questions about it |
| "catch me up" | [`catch-up`](skills/catch-up/SKILL.md) | Where an old project stands, what changed, and what to do next |
| "overview", "status", "what needs me?" | [`overview`](skills/overview/SKILL.md) | One plain-language screen of every open T3 Code chat: what's running, what's done, and the questions waiting on you. Answer them all in one place and each answer goes to the right chat |
| "settle chats", "which chat should I use?" | [`settle-chats`](skills/settle-chats/SKILL.md) | Reads every open T3 Code chat, settles the finished ones, and opens one new chat per next task with a self-contained brief |
| "set up agents", "write AGENTS.md" | [`agent-docs`](skills/agent-docs/SKILL.md) | Writes a project's `AGENTS.md`, plus a `CLAUDE.md` that imports it |
| "ship it", "open a PR", "merge it" | [`ship`](skills/ship/SKILL.md) | Opens a PR back to the branch the work came from (`main`, `prototype`, ...), watches checks and preview deploys (Vercel, Railway, Render, ...), fixes real failures, and merges when told |

[`global/AGENTS.md`](global/AGENTS.md) holds the rules that apply
everywhere: how I like work done, git rules (no AI attribution in commits or
PRs), and when to ask first (risky changes, anything that costs money).

**Decisions stay mine.** I'm a junior engineer, and I want to understand and
explain how my projects are built. At every key decision (a library, data
model, API shape, auth approach or trade-off) the AI stops, shows me the
options with pros and cons, and I pick. Each choice is logged in the
project's `docs/decisions.md`, which doubles as interview prep for "tell me
about a technical decision you made".

## How it works

```mermaid
flowchart TD
    A["💬 <b>You ask</b><br/>“Build a sign-up page”"]
    B["📝 <b>AI plans</b><br/>you make the key decisions"]
    C["🔨 <b>AI builds and tests it</b>"]
    D["🔍 <b>The other AI checks the work</b>"]
    E["📬 <b>You say “ship it”</b><br/>you get a link to try it out"]
    F["✅ <b>You say “merge it”</b><br/>the change goes live"]

    A --> B --> C --> D --> E --> F
    D -. "found a problem" .-> C

    classDef you fill:#dbeafe,stroke:#2563eb,stroke-width:2px,color:#0f172a
    classDef ai fill:#f1f5f9,stroke:#94a3b8,color:#0f172a
    class A,E,F you
    class B,C,D ai
```

Blue steps are you. Grey steps are the AI.

1. **You ask** for a change in Claude Code or Codex, in plain words.
2. **The AI plans.** For anything big or risky, it shows you a short plan
   first and waits for your OK. Whenever there's a real choice to make (a
   library, how data is stored, a trade-off), it explains the options and
   you pick. Small fixes skip this.
3. **It builds and tests the change**, and opens the app to check it looks
   right on a phone and on a desktop.
4. **The other AI checks the work.** If Claude built it, Codex reviews it,
   and the other way round. Anything wrong goes back to step 3.
5. **"Ship it"** puts the change up for review as a *pull request*: a
   proposed change that isn't live yet. You get a preview link to try it.
6. **"Merge it"** makes it official.

### Under the hood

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

It needs a working Python 3.8+. It tries `python3`, `python`, `py -3`, then
`uv run --no-project python`, and uses the first one that actually runs, for
both the install and the guard hook.

**Windows:** run it from Git Bash, with Developer Mode on (Settings > System >
For developers). Without Developer Mode, Git Bash quietly copies files
instead of linking them, so the installer refuses to run until it's on.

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
