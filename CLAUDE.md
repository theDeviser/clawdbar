# Clawdbar — guide for Claude Code agents

Clawdbar is a macOS menu-bar app that shows Claude Code's live state on the
MacBook Pro Touch Bar:
- the Clawd mascot
- live status text
- 5-hour and weekly plan-limit bars
- permission buttons
- a Talk (dictation) button
- a winter theme
- Clawd's side project while Claude works (a town built one block per tool
  call) and pixel-art cutscenes while Claude is idle (user-facing name; the code says
  scenes: `SceneView`, `make scene-preview`, config keys)

It's written in Swift (AppKit plus SwiftUI) with no dependencies, and the code is
about 1,700 lines. Private working notes live in `.internal/`, which is
git-ignored. Read `.internal/HANDOVER.md` first.

## Commands

```sh
make                      # build build/Clawdbar.app (this Mac's arch; CLT can't build x86_64)
make install              # build + install to ~/Applications + register hooks (idempotent)
make uninstall            # remove app, hooks, F18 shortcut (backs up first)
make release              # dist/Clawdbar-X.Y.Z.zip + .sha256 (CI does universal + notarize)
python3 scripts/make-demo.py   # regenerate docs/assets/demo.svg
```

After every reinstall the Accessibility approval resets, because the build is
ad-hoc signed. Ask the user to switch Clawdbar off and on in System Settings →
Privacy & Security → Accessibility, or the buttons won't press keys. Displaying
the bar doesn't need this.

## Verify visually

Never claim a UI change works without looking at it.

- **Real Touch Bar:** `screencapture -b out.png` captures only the Touch Bar.
  Bring Cursor to the front first (`osascript -e 'tell application "Cursor" to activate'`).
- **Drive states:** send hook-shaped JSON to `~/.clawdbar/clawdbar.sock`:
  `printf '%s' '{"hook_event_name":"PreToolUse","session_id":"t","tool_name":"Read","tool_input":{"file_path":"/a/b.swift"}}' | nc -U -w1 ~/.clawdbar/clawdbar.sock`.
  Finish with `SessionEnd` for the same `session_id`. Wait about 2 s after
  launch before sending, because the socket opens late.
- **Sprites and Settings off-screen:** compile a small harness with every source
  except `App/main.swift` (use `find … -print0 | xargs -0 swiftc`, since the
  path contains a space). Render `MascotView` or `SettingsView` with
  `cacheDisplay`.
- **Demo SVG:** freeze a moment in headless Chrome. Wrap the SVG in HTML with
  `*{animation-delay:-Ts!important;animation-play-state:paused!important}` and
  pass `--screenshot`.
- **Talk end to end:** Cursor's log
  `~/Library/Application Support/Cursor/logs/<latest>/window*/exthost/Anthropic.claude-code/Claude VSCode.log`
  prints `Starting speech-to-text` when dictation really starts. To press Talk
  from a script, send `{"hook_event_name":"ClawdbarDebugMic","action":"down"}`
  then `"up"`. It's accepted only when `"diagnostics": true`.

## Rules

1. **One fixed-width bar** (`Layout.width = 624`). The Touch Bar silently drops overflowing items. Only the status title may shrink.
2. **Contrast:** text needs at least 4.5:1 and bars at least 3:1 on black. Never signal with colour alone. Honour Reduce motion: `Frame.still` must still read.
3. **Privacy:** no network access, no transcripts, no prompt text, no credentials. From `~/.claude.json` read only `cachedUsageUtilization`, plus the numeric `lastTotal*Tokens` and `lastStartTime` when the user turns on token counts.
4. **Original work:** don't reference, copy from or link to other Touch Bar or Claude-bar projects in code or docs. No franchise names, quotes or characters. The one exception, approved by the owner: the duel's "Clawd Max: Special edition" plays two voice clips licensed from Toei Animation (`omae.wav`, `nani.wav`), credited in `Resources/Sounds/CREDITS.md` and on the website. The side project's background music, "Numbers" by Temporex (`numbers.*`), is likewise an owner-approved exception, credited there and on the website's Special mentions page. Never write that it's "used with permission" anywhere public: the permission was given to the owner personally. Don't add more. The side project's party line nods to a viral reel in its own words; never quote the reel. Its "HUSS HUSS HUSS" (`huss.mp3`) is a clip the owner supplied; use it exactly as supplied. Don't add more.
5. **Keep it lean:** delete dead code and add no dependencies. Every widget has a fixed width documented in `TouchBarController.swift`.
6. **Changelog:** add every user-visible change under `## [Unreleased]` in `CHANGELOG.md`. Never commit `.internal/`.
7. **Clawd geometry** lives in `ClawdSprite.swift` *and* `scripts/make-demo.py`. Change them together.
