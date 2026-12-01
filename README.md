<p align="center">
  <img src="docs/assets/banner.svg" alt="Clawdbar — Claude Code, live on your MacBook Touch Bar" width="100%">
</p>

<p align="center">
  <img alt="macOS 12+" src="https://img.shields.io/badge/macOS-12%2B-black">
  <img alt="Touch Bar MacBook Pro 2016–2022" src="https://img.shields.io/badge/Touch%20Bar-2016%E2%80%932022-black">
  <a href="LICENSE"><img alt="MIT License" src="https://img.shields.io/badge/license-MIT-blue"></a>
</p>

**Clawdbar puts Claude Code on your MacBook Pro's Touch Bar.** [Try it in your browser →](https://thedeviser.github.io/clawdbar/) See what Claude
is doing, how much of your plan is left, and answer permission prompts with one
tap, without leaving the keyboard.

<p align="center">
  <img src="docs/assets/demo.svg" alt="Animated demo: live status, permission buttons, plan limits, Talk and the Clawd mascot" width="100%">
</p>

## What you get

- **Live status:** `Reading AppDelegate.swift`, `Pondering…`, then `Done · 3 files edited`, with a timer. After a minute the bar settles back to Ready. Running several sessions? The one that needs you comes first, and tapping the status shows which project it is and brings its window forward.
- **Plan limits:** how full your 5-hour and weekly limits are, and how long until each resets (`3h`, `2d`). Tap a bar for the exact time.
- **One-tap permissions:** **Allow Once · Always Allow · Reject**.
- **Talk:** tap or hold to dictate to Claude in Cursor, VS Code or the terminal. While you speak, the bar shows **Listening…**, then **Transcribing…**, with **Send** and **Clear** buttons right there.
- **Clawd:** a mascot who acts out what Claude is doing: he carries files while Claude reads and hammers while it edits. Tap him for a trick; swipe him sideways to switch mascot. He has coffee in the morning and gets drowsy late at night. Choose an outfit, or [make your own mascot](#make-your-own-mascot).
- **Limit breaks:** when a limit runs out, Clawd naps, the bar counts down to the reset, and suggests something to do away from the screen.
- **Idle parade:** leave the bar alone for a while and the mascots march across it in single file, led by Tempo the drummer, with confetti drifting behind them. Any touch ends it.
- **Model and tokens:** an optional Model widget shows your default model and the session's mode, and opt-in token counts show your last session and today's total.
- **Private by design:** no network access, no prompt text, no credentials. [More](#privacy).

![The real Touch Bar: Clawd, Talk, live status, and both limits with time left](docs/assets/touchbar-status.png)
![A permission prompt: Allow Once, Always Allow, Reject](docs/assets/touchbar-permission.png)

## Install

You need a **MacBook Pro with a Touch Bar** (any 2016–2022 model, Intel or
Apple silicon), **macOS 12+** and **Claude Code** signed in with a Claude plan.

```sh
brew tap theDeviser/clawdbar https://github.com/theDeviser/clawdbar
brew trust thedeviser/clawdbar      # Homebrew asks you to trust third-party taps
brew install clawdbar && clawdbar-setup
```

Homebrew builds Clawdbar on your Mac, installs it to `~/Applications` and
connects it to every Claude Code you use: terminal, Cursor, VS Code and the
Claude app. Apps built on your own Mac open without a security warning, and
you don't need an Apple account. Without Homebrew, use
`git clone … && cd clawdbar && make install`.

Then:

1. **Allow Accessibility** when macOS asks (System Settings → Privacy &
   Security → Accessibility → **Clawdbar**). It only presses keys when you tap
   a button. macOS asks again after each update.
2. **For Talk,** turn on Claude's voice mode (`/voice`).

<details>
<summary>Prefer a download?</summary>

Get `Clawdbar-0.1.0.zip` from the [latest release](../../releases/latest),
unzip it and run `./scripts/install.sh`. Until releases are notarized by Apple, macOS asks once:
choose **System Settings → Privacy & Security → Open Anyway**. You can check
that a download was built by this repo's CI with
`gh attestation verify Clawdbar-0.1.0.zip --repo theDeviser/clawdbar`.
</details>

## Make it yours

Open **Settings** from the Clawd icon in the menu bar, or hold the mascot on the
Touch Bar. A full-size preview shows your bar as you change it:

- Turn widgets on or off and drag them into any order.
- Choose limit labels: time left (`3h`), reset time (`4:30`) or the window (`5h`).
- Pick a mascot and outfit, and preview every mood.
- Sounds: small chirps when Claude finishes or needs you while you're in another app (default), always, or off.
- **Advanced:** token counts, the idle parade's timing, how old the usage numbers are, and diagnostics.

### Make your own mascot

1. Settings → **New Mascot…**: add a square picture, a name and a short description.
2. Paste the command it copies (`/clawdbar-mascot your-name`) into any Claude Code chat.
3. Claude draws a pixel version. Click **Reload** and pick it.

Claude does the drawing with your plan. Clawdbar only saves the brief on your Mac.

### Community mascots

Mascots made by other users ship with the app. Pick them from Settings → Mascot,
and give yours a name if you like. So far there's **Tempo**, the drum major who
leads the parade, and **Sunny**, a pup in a propeller beanie with a swirl
lollipop. Meet them, with their backstories, in the
[mascot gallery](https://thedeviser.github.io/clawdbar/mascots.html).
**Made one you love?** [Donate it](CONTRIBUTING.md#donate-a-mascot), and it
can ship in the next release with your name on it.

<p align="center"><img src="docs/assets/mascot-moods.png" alt="Clawd's moods, in plain, winter and propeller outfits, and Sparky" width="100%"></p>

## Sounds

Small original chirps, each timed to what happened. Click a name to hear it.

| Sound | When |
|---|---|
| [Needs you](Resources/Sounds/attention.wav) | Claude asks for permission |
| [Done](Resources/Sounds/done.wav) | Claude finishes a turn |
| [Limit reached](Resources/Sounds/rest.wav) | A plan limit runs out |
| [Talk on](Resources/Sounds/talk-start.wav) / [off](Resources/Sounds/talk-stop.wav) | You start or stop dictating |
| [Tap](Resources/Sounds/tap.wav) | You tap a mascot, limit or button |

By default you only hear the first three, and only while you're in another
app, so you don't have to keep watching the bar. Settings → Sounds offers Off
and Always too, and the ▶︎ button plays a sample. In Settings, choosing a mood
on the mascot stage plays its sound.

## Privacy

- **No network code.** Clawdbar never fetches anything. Plan usage comes from the cache Claude Code keeps on disk and refreshes while you work. If nothing has refreshed it for 30 minutes, the bar dims the numbers and says how old they are.
- **Token counts are opt-in** and read only the totals Claude Code saves when a session ends. They're numbers, never your conversations.
- **Minimal data.** The hook relay passes only what the bar shows: event, tool, file *name*. Prompt text and file contents never reach the app.
- **Checked on every change.** CI fails any change that adds network, transcript or credential access (`make privacy`), and runs CodeQL and a secret scan.

Details: [SECURITY.md](SECURITY.md).

## Uninstall

```sh
clawdbar-uninstall && brew uninstall clawdbar     # or: make uninstall
```

Add `--purge` to `clawdbar-uninstall` to delete your settings too.

Every file it edits is backed up first.

<details>
<summary>Troubleshooting</summary>

| Symptom | Fix |
|---|---|
| Buttons or Talk do nothing | The bar says *Allow Clawdbar in Accessibility*. Turn Clawdbar off and on in Accessibility settings, as every update needs. |
| Bar never appears | Is a Claude session running, with your editor or terminal in front? Turn on **Diagnostics** in Settings and check `~/.clawdbar/events.log`. |
| Talk does nothing in an editor | Turn on voice (`/voice`) and re-run `make install` so it can add the shortcut. |
</details>

<details>
<summary>How it works</summary>

```
Claude Code ──hooks──▶ clawdbar-relay.sh ──private socket──▶ Clawdbar.app ──▶ Touch Bar
~/.claude.json (usage cache) ─────────────read-only────────────▶     │
                        keys (esc · 1 · 2 · F18 · Return …) ◀─────┘
```

Claude Code's hooks report what's happening. The relay forwards a minimal
summary over a private socket, and the app draws the bar. Buttons press the
matching key in the app in front. Putting content on the Touch Bar from a
background app needs a system method that isn't public API, so Clawdbar can't
be on the Mac App Store
([`TouchBarPresenter.swift`](Sources/Clawdbar/TouchBar/TouchBarPresenter.swift)).
</details>

## Releases

Every change people will notice goes under **Unreleased** in
[CHANGELOG.md](CHANGELOG.md). A release moves those notes under a version
number, and tagging `vX.Y.Z` makes CI build the universal app, attach a signed
build record, and publish a GitHub Release with those notes. Homebrew users get
it with `brew upgrade clawdbar && clawdbar-setup`.

## Contributing

Code, docs and mascots are all welcome. See [CONTRIBUTING.md](CONTRIBUTING.md).

<a href="https://github.com/theDeviser/clawdbar/graphs/contributors"><img src="https://contrib.rocks/image?repo=theDeviser/clawdbar" alt="Contributors"></a>

## License

MIT, see [LICENSE](LICENSE).

*Clawdbar is an independent project, not affiliated with or endorsed by Anthropic. "Claude", "Claude Code" and Clawd are trademarks of Anthropic, PBC. See [NOTICE](NOTICE).*
