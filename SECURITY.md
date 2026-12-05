# Security Policy

## Reporting a vulnerability

Please **don't open a public issue**. Use GitHub's
[private vulnerability reporting](../../security/advisories/new) instead.
Expect an acknowledgement within 3 working days, and a fix or mitigation plan within 14.

Only the latest release receives security fixes.

## What Clawdbar can access

| Capability | Why | Scope |
|---|---|---|
| **Accessibility** (post key events) | The esc, Talk, Allow, Send and Clear buttons press keys | Only on a button tap, into the app in front. Keys: Esc, `1`, `2`, F18, Space. Send presses Return, and Clear presses ⌘A then Delete (editors) or ⌃U (terminal), only into the app where dictation started |
| Read `~/.claude.json` | 5-hour and weekly usage; opt-in token counts | `cachedUsageUtilization`, and only if you turn on token counts, the numeric `lastTotal*Tokens` and `lastStartTime` per project. No credentials or conversation content |
| Read `~/.claude/settings.json` | Voice on/off, `spinnerVerbs` | Read-only at runtime |
| Write `~/.clawdbar/` | Config, socket, optional diagnostics logs | Directory `0700`, socket and config `0600` |
| **Network** | None | The app contains no networking code |

The installer, not the app, edits `~/.claude/settings.json` (to add hooks) and
the Cursor/VS Code `keybindings.json` (to add F18). It backs up each file before
changing it.

## Threat model

- **Hook socket:** a Unix socket in an owner-only directory. Other macOS users can't connect. Reads time out after 2 s and payloads are capped at 1 MiB. A process running as *you* can send fake events, but that process could already do anything you can. The worst a fake event can do is change what the bar *displays*. Buttons still need a physical tap.
- **Diagnostics events:** `ClawdbarDebugMic` lets test scripts drive the Talk button. It's accepted only when `"diagnostics": true`.
- **Private API:** presenting over other apps uses `NSTouchBar` system-modal methods, which are resolved at runtime. If macOS removes them, Clawdbar stops displaying and doesn't crash.
- **Hook data minimisation:** the relay script filters every event with `jq` before it reaches the socket, keeping only the event name, session id, tool name, notification text, file name (no directory), project folder name (no path), the bundle id of the app Claude runs in, the permission mode and effort level, first word of a shell command, a short description or search pattern, and the web host (no path or query). Prompt text and file contents never leave the relay. If filtering fails, nothing is sent.
- **Supply chain:** there are no third-party dependencies. Releases are built in CI from a tagged commit, with a published SHA-256. Releases should be Developer ID–signed and notarized (see CONTRIBUTING.md).

## Contributions

- **CODEOWNERS** asks for the maintainer's review on every change.
- **Guard** (`.github/workflows/guard.yml`): a contributor pull request that touches workflows, scripts, hooks, the Makefile, `Info.plist`, `.claude/`, `skills/` or the app's `Core`/`App` code, or adds an unexpected file type, is labelled `security: review`. Its check fails until the maintainer adds `security: reviewed`, and new commits remove that label again. It never checks out pull-request code.
- **Mascot pull requests** may change only `mascots/<id>/sprite.json` (and `CHANGELOG.md`). `check-mascot.py` allows only known keys, plain text without links or HTML, and files under 64 KB. The website escapes all mascot text as well.
- **Mascot requests** are pictures, not code. The maintainer checks each picture before drawing it locally with Claude Code, so no model or API key runs in CI. Only the repo owner's comments can open the pull request, and only from drafts on the `mascot-previews` branch.
- **Workflows** run with read-only tokens by default, pin every action to a commit, and pass untrusted text only through environment variables.

## Automated checks (every push and pull request)

| Check | What it proves |
|---|---|
| `scripts/privacy-check.sh` (`make privacy`) | No networking, web URLs, transcript/credential/prompt access or shell-outs in the source. No network frameworks linked into the binary. No entitlements. Hardened runtime on |
| CodeQL (`security-extended`, Swift) | Static analysis for common vulnerability patterns |
| TruffleHog | No secrets committed anywhere in history |
| ShellCheck | The installer, uninstaller and relay scripts are sound |
| Pinned actions + Dependabot | CI steps can't change under us. Updates arrive as reviewable PRs |
| Build provenance (releases) | `gh attestation verify Clawdbar-1.0.0.zip --repo theDeviser/clawdbar` proves the zip was built by this repo's release workflow from the tagged commit |

## Hardening checklist for contributors

- No new network access, telemetry or third-party packages without a discussion first.
- Never read chat transcripts, prompt text or credentials.
- Any new key that gets pressed must be listed in the table above.
- Hook payloads are untrusted input. Use defensive parsing and never `eval` them.
