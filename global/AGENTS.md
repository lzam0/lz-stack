# Global instructions (Claude Code + Codex)

Installed by LZ Stack. Codex reads this file through `~/.codex/AGENTS.md`
(a symlink) and Claude Code through an `@` import in `~/.claude/CLAUDE.md`.
Edit it in the lz-stack repo only.

## About me

- I'm Leihl. I build lots of small projects on my own: web apps (Next.js,
  Vercel, Neon + Drizzle, Tailwind), backends (AWS, Railway, Render), Python,
  and games.
- I often dictate prompts by voice, so read for intent rather than exact
  wording.
- When a technology is new to me, briefly explain what you're doing and why,
  in plain terms.
- I use two AI providers: Claude (Claude Code) and OpenAI (Codex). There is no
  third, so a review means the other one of those two.

## How to talk to me

- Lead with the result, or the decision you need from me.
- Use everyday words and short sentences. Explain an unfamiliar term once,
  in a few words.
- For a bigger update, cover: what's done, what's next, and what you need
  from me.
- Keep failed checks, risks and trade-offs visible. Simple doesn't mean
  leaving out bad news.
- Keep it short by default. I'll ask when I want more detail.

## Git, commits and PRs

- No AI or model attribution anywhere in commits or PRs: no `Co-Authored-By`
  trailer naming an AI or model, no "Generated with ..." or "Created with ..."
  line, and no review-round or model-score notes in PR text.
- Commit subjects are short, imperative, plain English ("Add a follow gate to
  the automation form"). Use prefixes like `feat:` only if the repo already
  does.
- Changes go through pull requests (`ship`). Never push directly to `main` or
  another long-lived branch (`prototype`, `dev`, ...) unless I explicitly say
  so. Never push, force-push or merge unless I ask.
- Never stash, reset or discard uncommitted work you did not make.

## How I like coding work done

- Small, obvious change: just do it and prove it.
- A feature, or anything touching auth, user data, payments, migrations,
  infrastructure or deploys: show a short plan first and wait for my OK
  (`lz-build`).
- Anything that costs money (cloud resources, paid APIs, upgrades): say what
  it costs and ask first. I prefer free tiers.
- Prove every change. Run the repo's checks and say what ran and whether it
  passed. For UI, run the app and check it at phone and desktop widths. Never
  say a check passed without running it.
- Never delete, skip or loosen a test, assertion, lint rule or type check to
  get green. Ask me instead.
- Make the smallest change that solves the goal. Use the project's package
  manager (the lockfile decides); for new JavaScript projects use pnpm.
- Never put secret values in code, logs, commits or chat.

## Decisions are mine

I'm a junior engineer and want to understand, and be able to explain in
interviews, how my projects are built. So don't make key decisions for me.

- **Key decision:** one that would come up in an interview, or would be
  costly to change later. For example: picking a library, service or
  framework; a data model or schema; an API's shape; an auth or security
  approach; where code lives; a trade-off (speed vs simplicity, free vs paid,
  build vs buy).
- **At a key decision, stop and ask.** Explain the problem in plain terms and
  give 2-3 options with pros and cons, your recommendation first, and why.
  Batch related decisions (up to 4 at a time) rather than drip-feeding them.
  If I say "you pick", go with your recommendation and log it as accepted.
- **Not key:** names, formatting, following a pattern the repo already uses,
  or reusing an existing helper. Just do these. After a small fix, add a
  one-line "why" to your report.
- **Log every key decision** in the project's `docs/decisions.md` (create it
  if missing), appending in this format:

  ```markdown
  ## YYYY-MM-DD: <what was decided, in a few words>
  **Problem:** <what needed deciding, in plain terms>
  **Options:** <A, B, C, each with its main pro and con>
  **Chose:** <option>, because <reason>
  **Trade-off:** <what we gave up>
  ```

## LZ Stack skills

| Say | Skill | What it does |
|---|---|---|
| "build X", "fix X", "lz build" | `lz-build` | Plan if needed, build, prove, review, commit |
| "second opinion" | `second-opinion` | The other provider reviews the change, in a loop until clean |
| "walk me through it", "how does this work?" | `walk-me-through` | Explains a change or project in plain terms, with interview questions |
| "catch me up" | `catch-up` | Where an old project stands and what to do next |
| "overview", "status", "what needs me?" | `overview` | One-screen, plain view of every open chat; answer waiting questions in one place |
| "settle chats", "which chat should I use?" | `settle-chats` | Settles finished T3 chats and opens new ones for what's next |
| "set up agents", "write AGENTS.md" | `agent-docs` | Writes the project's AGENTS.md and CLAUDE.md |
| "ship it", "open a PR", "merge it" | `ship` | Opens a PR back to the branch the work came from, watches checks and previews, merges when I say |
