#!/bin/bash
# Clawdbar installer. Idempotent — safe to run again after every update.
#   1. installs Clawdbar.app to ~/Applications
#   2. installs the hook relay to ~/.clawdbar (owner-only)
#   3. writes a safe default config if you don't have one
#   4. registers Claude Code hooks in ~/.claude/settings.json (merged; backed up)
#   5. finds every place you use Claude Code on this Mac and adds the Talk
#      shortcut (F18 → Claude dictation) to each editor that has the Claude
#      Code extension: Cursor, VS Code, VS Code Insiders, Windsurf, VSCodium
#   6. installs the clawdbar-mascot skill to ~/.claude/skills (user level)
#
# Hooks and the skill live in ~/.claude, which every Claude Code surface on
# this Mac shares (CLI, editor extensions, the desktop app's Code tab), in
# every project. One install covers them all.
set -euo pipefail
cd "$(dirname "$0")/.."

# Homebrew (APP_SRC set by clawdbar-setup), a source build (make), or a
# downloaded release package (app at the root).
APP_SRC="${APP_SRC:-build/Clawdbar.app}"
[ -d "$APP_SRC" ] || APP_SRC="Clawdbar.app"
APP_DEST="$HOME/Applications/Clawdbar.app"
DIR="$HOME/.clawdbar"
SETTINGS="$HOME/.claude/settings.json"
RELAY="$DIR/clawdbar-relay.sh"
STAMP=$(date +%Y%m%d-%H%M%S)

[ -d "$APP_SRC" ] || { echo "No Clawdbar.app found — run 'make' first." >&2; exit 1; }
command -v jq >/dev/null || { echo "jq is required (macOS 15+ ships it at /usr/bin/jq)." >&2; exit 1; }

echo "→ Installing app to $APP_DEST"
mkdir -p "$HOME/Applications" "$DIR" "$HOME/.claude"
chmod 700 "$DIR"
pkill -x Clawdbar 2>/dev/null && sleep 1 || true
rm -rf "$APP_DEST"
cp -R "$APP_SRC" "$APP_DEST"

echo "→ Installing hook relay to $RELAY"
install -m 700 hooks/clawdbar-relay.sh "$RELAY"

if [ ! -f "$DIR/config.json" ]; then
  echo "→ Writing default config to $DIR/config.json"
  install -m 600 config/config.example.json "$DIR/config.json"
fi

echo "→ Registering Claude Code hooks in $SETTINGS"
[ -f "$SETTINGS" ] || echo '{}' > "$SETTINGS"
cp "$SETTINGS" "$SETTINGS.bak-clawdbar-$STAMP"
tmp=$(mktemp)
jq --arg r "$RELAY" '
  reduce ("SessionStart","SessionEnd","UserPromptSubmit","PreToolUse","PostToolUse","Notification","Stop","SubagentStop") as $e (.;
    .hooks[$e] = ((.hooks[$e] // [])
      | if any(.[]; any(.hooks[]?; .command == $r)) then .
        else . + [{"hooks":[{"type":"command","command":$r}]}] end))
' "$SETTINGS" > "$tmp" && mv "$tmp" "$SETTINGS"

add_keybinding() {
  local file="$1"
  [ -d "$(dirname "$file")" ] || return 0
  [ -f "$file" ] || printf '[\n]\n' > "$file"
  grep -q 'claude-vscode.toggleDictation' "$file" && return 0
  cp "$file" "$file.bak-clawdbar-$STAMP"
  /usr/bin/python3 -I - "$file" <<'PY'
import sys, re
p = sys.argv[1]
s = open(p).read()
entry = '''    {
        // Clawdbar Touch Bar mic button → toggle Claude voice dictation
        "key": "f18",
        "command": "claude-vscode.toggleDictation"
    }'''
i = s.rstrip().rfind("]")
if i < 0:
    sys.exit("unrecognised keybindings.json — add the F18 binding by hand (see README)")
body = s[:i].rstrip()
sep = "" if body.endswith("[") else ","
s = body + sep + "\n" + entry + "\n" + s[i:]
open(p, "w").write(s)
PY
  echo "→ Added F18 → claude-vscode.toggleDictation to $file"
}
echo "→ Installing the clawdbar-mascot skill to ~/.claude/skills"
mkdir -p "$HOME/.claude/skills/clawdbar-mascot"
install -m 644 skills/clawdbar-mascot/SKILL.md "$HOME/.claude/skills/clawdbar-mascot/SKILL.md"

echo "→ Looking for Claude Code on this Mac"
editor() { # display name, Application Support folder, extensions folder
  local support="$HOME/Library/Application Support/$2/User"
  [ -d "$support" ] || return 0
  if compgen -G "$3/anthropic.claude-code-*" >/dev/null; then
    echo "  ✓ $1 with the Claude Code extension"
    add_keybinding "$support/keybindings.json"
  else
    echo "  • $1 is installed without the Claude Code extension. Add it, then re-run this for Talk."
  fi
}
editor "Cursor" "Cursor" "$HOME/.cursor/extensions"
editor "VS Code" "Code" "$HOME/.vscode/extensions"
editor "VS Code Insiders" "Code - Insiders" "$HOME/.vscode-insiders/extensions"
editor "Windsurf" "Windsurf" "$HOME/.windsurf/extensions"
editor "VSCodium" "VSCodium" "$HOME/.vscode-oss/extensions"
if command -v claude >/dev/null; then
  echo "  ✓ Claude Code in the terminal (Talk holds Space, Claude's push-to-talk key)"
fi
if [ -d /Applications/Claude.app ] || [ -d "$HOME/Applications/Claude.app" ]; then
  echo "  ✓ Claude desktop app (status, limits and permission buttons; Talk isn't available there)"
fi

# macOS ties Accessibility approval to the exact build. An entry left over
# from an older build stays switched on but no longer applies, and toggling it
# doesn't fix that, so clear it: the new build asks once, fresh.
# (Not needed when the app is signed with a real certificate: its approval
# carries over.)
if grep -q 'Signature=adhoc' <<< "$(codesign -dv "$APP_DEST" 2>&1)"; then
  tccutil reset Accessibility dev.clawdbar.app >/dev/null 2>&1 || true
fi

echo
echo "✓ Installed Clawdbar $(cat VERSION). Launching…"
open "$APP_DEST"
cat <<'MSG'

First run:
  • macOS will ask to let Clawdbar control your computer: choose Open System
    Settings and turn Clawdbar on under Accessibility. It only presses keys
    when you tap esc, Talk or Allow. You'll be asked again after each update.
  • Start a new Claude Code session; the Touch Bar switches to Claude mode
    whenever your editor or terminal is in front.
MSG
