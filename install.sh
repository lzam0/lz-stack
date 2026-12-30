#!/usr/bin/env bash
# LZ Stack installer: symlinks the Autobots agent pipeline from this repo into ~/.claude.
# Safe to re-run. Existing files that are not already links into this repo are backed up first.
#
# Usage:
#   ./install.sh              install (symlink files + register the guard hook)
#   ./install.sh --no-hook    install without registering the destructive-command guard
#   ./install.sh --uninstall  remove the symlinks and the guard hook entry
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CLAUDE_DIR="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
SETTINGS="$CLAUDE_DIR/settings.json"
BACKUP="$CLAUDE_DIR/backups/lz-stack-$(date +%Y%m%d-%H%M%S)"

FILES=(
  "agents/orchestrator.md"
  "agents/planner.md"
  "agents/implementer.md"
  "agents/reviewer.md"
  "docs/agent-protocol.md"
  "hooks/destructive-guard.py"
)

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

hook_settings() {
  # $1 = add | remove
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
        print("  guard hook already registered"); sys.exit(0)
    pre.append({"matcher": "Bash", "hooks": [{"type": "command", "command": cmd, "timeout": 10}]})
    print("  guard hook registered in settings.json")
else:
    before = len(pre)
    data["hooks"]["PreToolUse"] = [e for e in pre if not is_guard(e)]
    print("  guard hook removed" if len(data["hooks"]["PreToolUse"]) < before else "  guard hook was not registered")
os.makedirs(os.path.dirname(path), exist_ok=True)
with open(path, "w") as f:
    json.dump(data, f, indent=2, ensure_ascii=False)
    f.write("\n")
PY
}

if [ "$MODE" = "uninstall" ]; then
  echo "Uninstalling from $CLAUDE_DIR"
  for rel in "${FILES[@]}"; do
    dest="$CLAUDE_DIR/$rel"
    if [ -L "$dest" ] && [ "$(readlink "$dest")" = "$REPO/$rel" ]; then
      rm "$dest" && echo "  removed link $dest"
    fi
  done
  [ -f "$SETTINGS" ] && cp -p "$SETTINGS" "$SETTINGS.bak-lz-stack" && hook_settings remove
  echo "Done. Backups of earlier installs are in $CLAUDE_DIR/backups/."
  exit 0
fi

echo "Installing from $REPO into $CLAUDE_DIR"
for rel in "${FILES[@]}"; do
  src="$REPO/$rel"
  dest="$CLAUDE_DIR/$rel"
  mkdir -p "$(dirname "$dest")"
  if [ -L "$dest" ] && [ "$(readlink "$dest")" = "$src" ]; then
    echo "  ok      $rel"
    continue
  fi
  if [ -e "$dest" ] || [ -L "$dest" ]; then
    mkdir -p "$BACKUP/$(dirname "$rel")"
    mv "$dest" "$BACKUP/$rel"
    echo "  backup  $rel -> $BACKUP/$rel"
  fi
  ln -s "$src" "$dest"
  echo "  linked  $rel"
done
chmod +x "$REPO/hooks/destructive-guard.py"

if [ "$WITH_HOOK" = 1 ]; then
  if [ -f "$SETTINGS" ]; then
    mkdir -p "$BACKUP"
    cp -p "$SETTINGS" "$BACKUP/settings.json"
  fi
  hook_settings add
fi

echo
echo "Done. Start a pipeline with:  claude --agent optimus-prime"
echo "The guard hook applies to Claude Code sessions started after this install."
