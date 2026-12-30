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

command -v python3 >/dev/null || { echo "python3 is required." >&2; exit 1; }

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
  python3 -I - "$CLAUDE_DIR/CLAUDE.md" "$1" "$REPO/global/AGENTS.md" "$HOME" "$BEGIN" "$END" <<'PY'
import os, re, sys
path, action, target, home, begin, end = sys.argv[1:]
text = open(path).read() if os.path.exists(path) else ""
text = re.sub(re.escape(begin) + r".*?" + re.escape(end) + r"\n?", "", text, flags=re.S)
if action == "add":
    shown = "~" + target[len(home):] if target.startswith(home + "/") else target
    block = f"{begin}\n@{shown}\n{end}\n"
    text = (text.rstrip("\n") + "\n\n" if text.strip() else "") + block
os.makedirs(os.path.dirname(path), exist_ok=True)
open(path, "w").write(text)
print(f"  {'updated' if action == 'add' else 'cleaned'} {path}")
PY
}

hook_settings() {  # $1 = add | remove: register the guard as a PreToolUse hook
  python3 -I - "$SETTINGS" "$1" <<'PY'
import json, os, sys
path, action = sys.argv[1], sys.argv[2]
cmd = 'python3 -I "$HOME/.claude/hooks/destructive-guard.py"'
data = {}
if os.path.exists(path):
    raw = open(path).read()
    data = json.loads(raw) if raw.strip() else {}
pre = data.setdefault("hooks", {}).setdefault("PreToolUse", [])
def is_guard(entry):
    return any("destructive-guard" in h.get("command", "") for h in entry.get("hooks", []))
if action == "add":
    if any(is_guard(e) for e in pre):
        print("  ok      guard hook already registered"); sys.exit(0)
    pre.append({"matcher": "Bash", "hooks": [{"type": "command", "command": cmd, "timeout": 10}]})
    print("  added   guard hook to settings.json")
else:
    data["hooks"]["PreToolUse"] = [e for e in pre if not is_guard(e)]
    print("  removed guard hook from settings.json")
os.makedirs(os.path.dirname(path), exist_ok=True)
with open(path, "w") as f:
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
