#!/bin/bash
# Removes Clawdbar: app, hooks, Cursor/VS Code shortcut. Keeps ~/.clawdbar/config.json
# unless --purge is given. Every file it edits is backed up first.
set -euo pipefail
RELAY="$HOME/.clawdbar/clawdbar-relay.sh"
SETTINGS="$HOME/.claude/settings.json"
STAMP=$(date +%Y%m%d-%H%M%S)

pkill -x Clawdbar 2>/dev/null || true
rm -rf "$HOME/Applications/Clawdbar.app"
echo "→ Removed Clawdbar.app"

if [ -f "$SETTINGS" ]; then
  cp "$SETTINGS" "$SETTINGS.bak-clawdbar-$STAMP"
  tmp=$(mktemp)
  jq --arg r "$RELAY" '
    if .hooks then
      .hooks |= (with_entries(.value |= map(.hooks |= map(select(.command != $r)))
                 | .value |= map(select((.hooks | length) > 0)))
                 | with_entries(select((.value | length) > 0)))
    else . end' "$SETTINGS" > "$tmp" && mv "$tmp" "$SETTINGS"
  echo "→ Removed Clawdbar hooks from $SETTINGS"
fi

rm -rf "$HOME/.claude/skills/clawdbar-mascot"
echo "→ Removed the clawdbar-mascot skill"

for app in "Cursor" "Code" "Code - Insiders" "Windsurf" "VSCodium"; do
  f="$HOME/Library/Application Support/$app/User/keybindings.json"
  [ -f "$f" ] && grep -q 'claude-vscode.toggleDictation' "$f" || continue
  cp "$f" "$f.bak-clawdbar-$STAMP"
  /usr/bin/python3 -I - "$f" <<'PY'
import re, sys
p = sys.argv[1]; s = open(p).read()
s = re.sub(r',?\s*\{\s*//\s*Clawdbar[^\n]*\n\s*"key":\s*"f18",\s*"command":\s*"claude-vscode\.toggleDictation"\s*\}', '', s)
open(p, "w").write(s)
PY
  echo "→ Removed F18 shortcut from $f"
done

if [ "${1:-}" = "--purge" ]; then
  rm -rf "$HOME/.clawdbar"
  echo "→ Removed ~/.clawdbar"
else
  rm -f "$RELAY" "$HOME/.clawdbar/clawdbar.sock"
  echo "→ Kept ~/.clawdbar/config.json (use --purge to remove it)"
fi
tccutil reset Accessibility dev.clawdbar.app >/dev/null 2>&1 || true
echo "✓ Clawdbar uninstalled."
