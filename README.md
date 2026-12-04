<p align="center">
  <img src="docs/assets/banner.svg" alt="Clawdbar — Claude Code, live on your MacBook Touch Bar" width="100%">
</p>

<p align="center">
  <a href="https://github.com/theDeviser/clawdbar/stargazers"><img alt="GitHub stars" src="https://img.shields.io/github/stars/theDeviser/clawdbar?style=flat&logo=github&label=stars&color=D77757"></a>
  <a href="https://github.com/theDeviser/clawdbar/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/theDeviser/clawdbar?color=black"></a>
  <a href="https://github.com/theDeviser/clawdbar/actions/workflows/ci.yml"><img alt="CI" src="https://github.com/theDeviser/clawdbar/actions/workflows/ci.yml/badge.svg"></a>
  <a href="https://github.com/theDeviser/clawdbar/graphs/contributors"><img alt="Contributors" src="https://img.shields.io/github/contributors/theDeviser/clawdbar?color=D77757"></a>
  <a href="https://github.com/theDeviser/clawdbar/pulls?q=is%3Apr+label%3Ascene+is%3Amerged"><img alt="Community scenes" src="https://img.shields.io/github/issues-pr-closed/theDeviser/clawdbar/scene?label=scenes%20merged&color=black"></a>
  <a href="LICENSE"><img alt="MIT License" src="https://img.shields.io/github/license/theDeviser/clawdbar?color=blue"></a>
  <img alt="macOS 12+" src="https://img.shields.io/badge/macOS-12%2B-black">
  <img alt="Touch Bar MacBook Pro 2016–2022" src="https://img.shields.io/badge/Touch%20Bar-2016%E2%80%932022-black">
</p>

**Clawdbar puts Claude Code on your MacBook Pro's Touch Bar.** [Try it in your browser →](https://thedeviser.github.io/clawdbar/) See what Claude
is doing, how much of your plan is left, and answer permission prompts with one
tap, without leaving the keyboard.

<p align="center">
  <img src="docs/assets/demo.svg" alt="Animated demo: live status, permission buttons, plan limits, Talk and the Clawd mascot" width="100%">
</p>

## What you get

- **Live status:** `Reading AppDelegate.swift`, `Pondering…`, then `Done · 3 files edited`, with a timer. After a minute the bar settles back to Ready. Running several sessions? The one that needs you comes first, and tapping the status shows which project it is and brings its window forward.
- **Plan limits:** how full your 5-hour and weekly limits are, and how long until each resets (`3h`, `2d`). Tap a bar for the exact time. Short on room? Switch to **Rings**: one small dial, 5-hour inside, week outside (Settings → Touch Bar → Limits style).
- **One-tap permissions:** **Allow Once · Always Allow · Reject**.
- **Talk:** tap or hold the mic to dictate to Claude in Cursor, VS Code or the terminal. While you speak, the bar shows **Listening…**, then **Transcribing…**, with **Send** and **Clear** buttons right there.
- **Clawd:** a mascot who acts out what Claude is doing: he carries files while Claude reads and hammers while it edits. Tap him for a trick; swipe him sideways to switch mascot. He has coffee in the morning and gets drowsy late at night. Choose an outfit, or [make your own mascot](#make-your-own-mascot).
- **Limit breaks:** when a limit runs out, Clawd naps, the bar counts down to the reset, and suggests something to do away from the screen.
- **Idle scenes:** leave the bar alone and it puts on a show, with speech bubbles, K.O.s and alternative endings, while your mascot turns to watch. [Five so far](#scenes). Any touch or Claude update ends it.
- **Model and tokens:** an optional Model widget shows your default model and the session's mode, and opt-in token counts show your last session and today's total.
- **Private by design:** no network access, no prompt text, no credentials. [More](#privacy).

![The real Touch Bar: Clawd, the mic, live status, and both limits](docs/assets/touchbar-status.png)
![A permission prompt: Allow Once, Always Allow, Reject](docs/assets/touchbar-permission.png)

## Install

You need a **MacBook Pro with a Touch Bar** (any 2016–2022 model, Intel or
Apple silicon), **macOS 12+** and **Claude Code** signed in with a Claude plan.

```sh
brew tap theDeviser/clawdbar https://github.com/theDeviser/clawdbar
brew trust thedeviser/clawdbar      # Homebrew asks you to trust third-party taps
brew install clawdbar && clawdbar-setup
```

**Or let your agent do it.** Paste this into Claude Code (or any coding agent):

```text
Install Clawdbar on this Mac: follow https://thedeviser.github.io/clawdbar/llms.txt
```

It checks for a Touch Bar, reads [SECURITY.md](SECURITY.md) with you, builds
from source and tells you the one switch to flip.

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

Get `Clawdbar-0.2.1.zip` from the [latest release](../../releases/latest),
unzip it and run `./scripts/install.sh`. Until releases are notarized by Apple, macOS asks once:
choose **System Settings → Privacy & Security → Open Anyway**. You can check
that a download was built by this repo's CI with
`gh attestation verify Clawdbar-0.2.1.zip --repo theDeviser/clawdbar`.
</details>

## Make it yours

Open **Settings** from the Clawd icon in the menu bar, or hold the mascot on the
Touch Bar. A full-size preview shows your bar as you change it:

- Turn widgets on or off and drag them into any order.
- Choose limit labels: time left (`3h`), reset time (`4:30`) or the window (`5h`).
- Pick a mascot and outfit, and preview every mood.
- Sounds: small chirps when Claude finishes or needs you while you're in another app (default), always, or off.
- **Scenes & Seasons:** which idle scene plays and after how long, the winter theme, and a button to play any scene now.
- **Advanced:** token counts, how old the usage numbers are, and diagnostics.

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

## Scenes

When the bar is idle, a 30-second comic-strip scene plays where the status
sits. Watch them on the [Scenes page](https://thedeviser.github.io/clawdbar/scenes.html), or
start one from the menu bar → **Scenes**.

| Scene | When | What happens | Made by |
|---|---|---|---|
| **Parade** | Any time | Tempo drums the cast across the bar over falling confetti. | [@theDeviser](https://github.com/theDeviser) |
| **Duel** | Any time; a **rematch** when two sessions finish within a minute | Ref's call, a close-up on the eyes, taunts, three clashes, then a bow or a K.O. Rarely, a golden comeback: *"This is the power of the Clawd."* The score is kept. | [@theDeviser](https://github.com/theDeviser) |
| **Limit boss** | Your 5-hour limit passes 80% | The limit climbs out of its bar as a monster as big as your usage, hits back with a 429, and shrinks into a clock showing your real reset time. | [@theDeviser](https://github.com/theDeviser) |
| **The heist** | Late at night | One cookie, a laser grid and a guard's torch. Three endings. | [@theDeviser](https://github.com/theDeviser) |
| **Sleigh ride** | 1 Dec – 6 Jan | Reindeer, a present tossed onto the path, and a take-off over the tree. | [@theDeviser](https://github.com/theDeviser) |

**Got a scene in you? No Touch Bar needed.**
[Pitch it](https://github.com/theDeviser/clawdbar/issues/new?template=scene.yml) (the beats, the twist,
how it plays with the bar) and you're credited for the idea when it ships. Or build it: run
`/clawdbar-scene` in Claude Code, preview with `make scene-preview SCENE=<id>` in your browser,
and Claude opens the pull request. [How it works](https://thedeviser.github.io/clawdbar/scenes.html#make).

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

Scenes have their own effects (clashes, hits, the K.O. bell), played softly,
from free CC0 packs by Kenney, qubodup and artisticdude
([credits](Resources/Sounds/CREDITS.md)). Settings → Sounds → Scene sounds
turns just those off.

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

## For the Touch Bar crowd

The Touch Bar shipped on MacBook Pros from 2016 to 2020, and on the 13-inch M1
and M2 models, then quietly left. If you still have one, you're in a small,
loyal crowd, and Clawdbar is a love letter to that strip of glass: it finally
has something worth glancing at.

## Contributing

Code, docs, mascots and scenes are all welcome. See [CONTRIBUTING.md](CONTRIBUTING.md).
If Clawdbar made you smile, **[star the repo](https://github.com/theDeviser/clawdbar)**:
it's how other Touch Bar owners find it.

<a href="https://github.com/theDeviser/clawdbar/graphs/contributors"><img src="https://contrib.rocks/image?repo=theDeviser/clawdbar" alt="Contributors"></a>

## License

MIT, see [LICENSE](LICENSE).

*Clawdbar is an independent project, not affiliated with or endorsed by Anthropic. "Claude", "Claude Code" and Clawd are trademarks of Anthropic, PBC. See [NOTICE](NOTICE).*
