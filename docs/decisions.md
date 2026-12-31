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

## 2026-12-31: Find Python by running it, and use the same command for the guard hook
**Problem:** On Windows, `python3` and `python` can be Microsoft Store placeholders. They exist, so `command -v python3` passes, but running them only prints "Python was not found". The installer died before registering the guard hook, and the hook command `python3 -I ...` would have failed the same way.
**Options:** A) Try `python3` → `python` → `py -3` → `uv run --no-project python`, running each one, and write the first that works into the hook too: a small change that works on Mac and Windows, but the hook depends on uv on Windows. B) Write the absolute path of the interpreter found at install time into the hook: no uv call per command, but it breaks when uv upgrades or removes that Python. C) Rewrite the install steps without Python: the guard is Python anyway, and editing JSON in bash is brittle.
**Chose:** A, because it is the smallest fix and keeps one code path for both platforms.
**Trade-off:** On Windows each guarded Bash call starts Python through uv (about 0.1 s), and the guard stops working if uv is uninstalled.

## 2026-12-31: Real symlinks on Windows through Developer Mode
**Problem:** In Git Bash, `ln -s` silently copies files unless Windows allows symlinks. `~/.codex/AGENTS.md` was a stale copy, so edits to `global/AGENTS.md` never reached Codex. Folder junctions work without special rights, but only for folders, not files.
**Options:** A) Turn on Developer Mode once and set `MSYS=winsymlinks:nativestrict`, so `ln -s` makes real symlinks or fails loudly: the same as on Mac and works for files, but needs a one-time Windows setting. B) Junctions for folders and hard links for files: no setting change, but git checkout/pull rewrites files and silently breaks hard links. C) Copy files and re-copy on each install: the drift this fixes.
**Chose:** A, because it is the only option where file links stay correct without remembering to re-run the installer.
**Trade-off:** Developer Mode has to be on. It also allows sideloading apps, and the installer refuses to run on Windows without it.
