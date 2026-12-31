#!/usr/bin/env bash
# LZ Stack installer: links the skills and global instructions from this repo
# into Claude Code and Codex, so both tools share one copy.
# Safe to re-run. Anything it would replace is moved to a backup folder first.
#
# Usage:
#   ./install.sh              install skills, global AGENTS.md, and the guard hook
#   ./install.sh --no-hook    install without the destructive-command guard
#   ./install.sh --uninstall  remove everything this script installed
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CLAUDE_DIR="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
CODEX_DIR="${CODEX_HOME:-$HOME/.codex}"
AGENTS_SKILLS="$HOME/.agents/skills"   # Codex reads user skills from here
SETTINGS="$CLAUDE_DIR/settings.json"
BACKUP="$HOME/.lz-stack-backups/$(date +%Y%m%d-%H%M%S)"
BEGIN="<!-- BEGIN lz-stack -->"
END="<!-- END lz-stack -->"

MODE="install"
WITH_HOOK=1
for arg in "$@"; do
  case "$arg" in
    --no-hook) WITH_HOOK=0 ;;
    --uninstall) MODE="uninstall" ;;
    -h|--help) sed -n '2,9p' "$0"; exit 0 ;;
    *) echo "Unknown option: $arg" >&2; exit 1 ;;
  esac
done

# Find a Python that actually runs. On Windows, `python3` and `python` can be
# Microsoft Store placeholders that exist but only print "Python was not found",
# so each candidate is run, not just looked up. A Python inside a virtualenv
# is skipped: it would vanish from PATH once the venv is deactivated, and the
# hook command saved below must keep working in a fresh shell.
find_python() {
  local cand
  for cand in "python3" "python" "py -3" "uv run --no-project python"; do
    # shellcheck disable=SC2086  # word splitting is intended ("py -3")
    if (cd "$HOME" && env -u VIRTUAL_ENV -u CONDA_PREFIX $cand -c \
        'import sys; sys.exit(sys.version_info < (3, 8) or sys.prefix != sys.base_prefix)') >/dev/null 2>&1; then
      PY="$cand"; return 0
    fi
  done
  return 1
}
find_python || {
  echo "A working Python 3.8+ is required. Install one (for example with" >&2
  echo "'uv python install') so that python3, python, py -3 or uv works." >&2
  exit 1
}

# On Windows (Git Bash), `ln -s` silently makes a copy unless told otherwise.
# Ask for real symlinks, and stop with a clear message if Windows won't allow them.
case "$(uname -s)" in
  MINGW*|MSYS*|CYGWIN*)
    export MSYS=winsymlinks:nativestrict CYGWIN=winsymlinks:nativestrict
    probe="$(mktemp -d)"
    if [ "$MODE" = "install" ] && ! ln -s "$probe" "$probe/link" 2>/dev/null; then
      rm -rf "$probe"
      echo "Windows isn't allowing symlinks. Turn on Developer Mode" >&2
      echo "(Settings > System > For developers), then run this again." >&2
      exit 1
    fi
    rm -rf "$probe"
    ;;
esac

backup() {  # move $1 into the backup folder, keeping its path under $HOME
  local rel="${1#"$HOME"/}"
  mkdir -p "$BACKUP/$(dirname "$rel")"
  mv "$1" "$BACKUP/$rel"
  echo "  backup  $1 -> $BACKUP/$rel"
}

link() {  # link $2 -> $1, backing up whatever is at $2
  local src="$1" dest="$2"
  mkdir -p "$(dirname "$dest")"
  if [ -L "$dest" ] && [ "$(readlink "$dest")" = "$src" ]; then
    echo "  ok      $dest"; return
  fi
  if [ -e "$dest" ] || [ -L "$dest" ]; then backup "$dest"; fi
  ln -s "$src" "$dest"
  echo "  linked  $dest"
}

unlink_ours() {  # remove $1 only if it is a link into this repo
  if [ -L "$1" ] && [[ "$(readlink "$1")" == "$REPO"/* ]]; then
    rm "$1" && echo "  removed $1"
  fi
}

claude_md() {  # $1 = add | remove: manage the import block in CLAUDE.md
  $PY -I - "$CLAUDE_DIR/CLAUDE.md" "$1" "$REPO/global/AGENTS.md" "$HOME" "$BEGIN" "$END" <<'PY'
import os, re, sys
path, action, target, home, begin, end = sys.argv[1:]
text = open(path, encoding="utf-8").read() if os.path.exists(path) else ""
text = re.sub(re.escape(begin) + r".*?" + re.escape(end) + r"\n?", "", text, flags=re.S)
if action == "add":
    shown = "~" + target[len(home):] if target.startswith(home + "/") else target
    block = f"{begin}\n@{shown}\n{end}\n"
    text = (text.rstrip("\n") + "\n\n" if text.strip() else "") + block
os.makedirs(os.path.dirname(path), exist_ok=True)
open(path, "w", encoding="utf-8", newline="\n").write(text)
print(f"  {'updated' if action == 'add' else 'cleaned'} {path}")
PY
}

hook_settings() {  # $1 = add | remove: register the guard as a PreToolUse hook
  # The hook runs in whatever project Claude Code is in, where `uv run` would
  # pick up that project's (or an activated) virtualenv. So clear the venv
  # variables and run uv from $HOME; the guard reads the real working directory
  # from the hook payload.
  local hook_py="$PY" guard_arg
  [ "$PY" = "uv run --no-project python" ] &&
    hook_py='env -u VIRTUAL_ENV -u CONDA_PREFIX uv run --no-project --directory "$HOME" python'
  if [ "$CLAUDE_DIR" = "$HOME/.claude" ]; then
    guard_arg='"$HOME/.claude/hooks/destructive-guard.py"'   # expanded when the hook runs
  else
    printf -v guard_arg '%q' "$CLAUDE_DIR/hooks/destructive-guard.py"
  fi
  # Passed through the environment: Git Bash rewrites path-like arguments.
  LZ_HOOK_CMD="$hook_py -I $guard_arg" $PY -I - "$SETTINGS" "$1" <<'PY'
import json, os, sys
path, action = sys.argv[1:3]
cmd = os.environ["LZ_HOOK_CMD"]
# Our hook ends with this installer's guard path; the second form is what
# earlier versions of this installer wrote.
endings = (" " + cmd.split(" -I ", 1)[1], ' "$HOME/.claude/hooks/destructive-guard.py"')
data = {}
if os.path.exists(path):
    raw = open(path, encoding="utf-8").read()
    data = json.loads(raw) if raw.strip() else {}
pre = data.setdefault("hooks", {}).setdefault("PreToolUse", [])
def is_ours(e, h):  # only the hook this installer manages, not similarly named ones
    return e.get("matcher") == "Bash" and h.get("command", "").rstrip().endswith(endings)
if action == "add":
    guards = [h for e in pre for h in e.get("hooks", []) if is_ours(e, h)]
    if guards and all(h["command"] == cmd for h in guards):
        print("  ok      guard hook already registered"); sys.exit(0)
    if guards:  # registered earlier with another Python command: fix it in place
        for h in guards:
            h["command"] = cmd
        print("  updated guard hook command in settings.json")
    else:
        pre.append({"matcher": "Bash", "hooks": [{"type": "command", "command": cmd, "timeout": 10}]})
        print("  added   guard hook to settings.json")
else:
    kept = []
    for e in pre:  # drop only our hook; keep other hooks sharing the entry
        hooks = [h for h in e.get("hooks", []) if not is_ours(e, h)]
        if hooks or not e.get("hooks"):
            kept.append({**e, "hooks": hooks} if "hooks" in e else e)
    data["hooks"]["PreToolUse"] = kept
    print("  removed guard hook from settings.json")
os.makedirs(os.path.dirname(path), exist_ok=True)
with open(path, "w", encoding="utf-8", newline="\n") as f:
    json.dump(data, f, indent=2, ensure_ascii=False)
    f.write("\n")
PY
}

if [ "$MODE" = "uninstall" ]; then
  echo "Uninstalling LZ Stack"
  for dir in "$REPO"/skills/*/; do
    name="$(basename "$dir")"
    unlink_ours "$CLAUDE_DIR/skills/$name"
    unlink_ours "$AGENTS_SKILLS/$name"
  done
  unlink_ours "$CODEX_DIR/AGENTS.md"
  unlink_ours "$CLAUDE_DIR/hooks/destructive-guard.py"
  [ -f "$CLAUDE_DIR/CLAUDE.md" ] && claude_md remove
  [ -f "$SETTINGS" ] && hook_settings remove
  echo "Done. Earlier backups are in $HOME/.lz-stack-backups/."
  exit 0
fi

echo "Installing LZ Stack from $REPO"
echo "Skills (Claude Code + Codex):"
for dir in "$REPO"/skills/*/; do
  name="$(basename "$dir")"
  link "$REPO/skills/$name" "$CLAUDE_DIR/skills/$name"
  link "$REPO/skills/$name" "$AGENTS_SKILLS/$name"
done

echo "Global instructions:"
link "$REPO/global/AGENTS.md" "$CODEX_DIR/AGENTS.md"
if [ -f "$CLAUDE_DIR/CLAUDE.md" ]; then
  mkdir -p "$BACKUP/.claude" && cp -p "$CLAUDE_DIR/CLAUDE.md" "$BACKUP/.claude/CLAUDE.md"
fi
claude_md add

if [ "$WITH_HOOK" = 1 ]; then
  echo "Destructive-command guard (Claude Code):"
  chmod +x "$REPO/hooks/destructive-guard.py"
  link "$REPO/hooks/destructive-guard.py" "$CLAUDE_DIR/hooks/destructive-guard.py"
  if [ -f "$SETTINGS" ]; then
    mkdir -p "$BACKUP/.claude" && cp -p "$SETTINGS" "$BACKUP/.claude/settings.json"
  fi
  hook_settings add
fi

echo
echo "Done. Start a new Claude Code or Codex session to pick up the changes."
