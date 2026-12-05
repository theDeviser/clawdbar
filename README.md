<p align="center">
  <img src="docs/assets/banner.svg" alt="Clawdbar — Claude Code, live on your MacBook Touch Bar" width="100%">
</p>

<p align="center">
  <a href="https://github.com/theDeviser/clawdbar/stargazers"><img alt="GitHub stars" src="https://img.shields.io/github/stars/theDeviser/clawdbar?style=flat&logo=github&label=stars&color=D77757"></a>
  <a href="https://github.com/theDeviser/clawdbar/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/theDeviser/clawdbar?color=black"></a>
  <a href="https://github.com/theDeviser/clawdbar/actions/workflows/ci.yml"><img alt="CI" src="https://github.com/theDeviser/clawdbar/actions/workflows/ci.yml/badge.svg"></a>
  <a href="https://github.com/theDeviser/clawdbar/graphs/contributors"><img alt="Contributors" src="https://img.shields.io/github/contributors/theDeviser/clawdbar?color=D77757"></a>
  <a href="https://github.com/theDeviser/clawdbar/pulls?q=is%3Apr+label%3Ascene+is%3Amerged"><img alt="Community cutscenes" src="https://img.shields.io/github/issues-pr-closed/theDeviser/clawdbar/scene?label=cutscenes%20merged&color=black"></a>
  <a href="LICENSE"><img alt="MIT License" src="https://img.shields.io/github/license/theDeviser/clawdbar?color=blue"></a>
  <img alt="macOS 12+" src="https://img.shields.io/badge/macOS-12%2B-black">
  <img alt="Touch Bar MacBook Pro 2016–2022" src="https://img.shields.io/badge/Touch%20Bar-2016%E2%80%932022-black">
</p>

**Clawdbar puts Claude Code on your MacBook Pro's Touch Bar.** [Try it in your browser →](https://thedeviser.github.io/clawdbar/) See what Claude
is doing, how much of your plan is left, and answer permission prompts with one
tap, without leaving the keyboard. **While your agent works, Clawd keeps you
company:** beside the status and the timer he builds a little town, one block for
every step Claude takes, so there's something calm to watch instead of your phone.

It's a free, open-source (MIT) macOS menu-bar app for Touch Bar MacBook Pros
(2016–2022). It shows Claude Code's live status, your 5-hour and weekly usage
limits, Allow/Reject buttons and a dictation mic on the Touch Bar, for Claude Code
in the terminal, Cursor, VS Code and Windsurf. It never goes online.

<p align="center">
  <img src="docs/assets/demo.svg" alt="Animated demo: live status, permission buttons, plan limits, Talk and the Clawd mascot" width="100%">
</p>

## What you get

- **Live status:** `Reading AppDelegate.swift`, `Pondering…`, then `Done · 3 files edited`, with a timer. After a minute the bar settles back to Ready. Running several sessions? The one that needs you comes first, and tapping the status shows which project it is and brings its window forward.
- **Plan limits:** one small dial, 5-hour ring outside, week inside, with a legend of time left and how much is used (`3h 42%` · `Sat 12%`). Tap it for the exact resets. Prefer bars, or the dial on its own? Settings → Touch Bar → Limits style and Ring legend.
- **One-tap permissions:** **Allow Once · Always Allow · Reject**.
- **Talk:** tap or hold the mic to dictate to Claude in Cursor, VS Code or the terminal. While you speak, the bar shows **Listening…**, then **Transcribing…**, with **Send** and **Clear** buttons right there.
- **Clawd:** a mascot who acts out what Claude is doing: he carries files while Claude reads and hammers while it edits. Tap him for a trick; swipe him sideways to switch mascot. He has coffee in the morning and gets drowsy late at night. Choose an outfit, or [make your own mascot](#make-your-own-mascot).
- **Limit breaks:** when a limit runs out, Clawd naps, the bar counts down to the reset, and suggests something to do away from the screen.
- **Clawd's side project:** while Claude works (after 30 seconds), Clawd builds a little town between the status and the timer, a block for every step Claude takes, and hands back with "Your turn!" when it's done. A permission request or a question cuts straight to the bar. [More](#cutscenes).
- **Cutscenes:** leave the bar alone and it plays a pixel-art cutscene, with speech bubbles, K.O.s and alternative endings, while your mascot turns to watch. [Five so far](#cutscenes). Any touch or Claude update cuts straight back to work.
- **Model and tokens:** an optional Model widget shows your default model and the session's mode, and opt-in token counts show your last session and today's total.
- **Private by design:** no network access, no prompt text, no credentials. [More](#privacy).

![The real Touch Bar: Clawd, the mic, live status, and both limits as rings](docs/assets/touchbar-status.png)
![A permission prompt: Allow Once, Always Allow, Reject](docs/assets/touchbar-permission.png)
![Clawd's side project: the town he builds while Claude works](docs/assets/touchbar-town.png)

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

Get `Clawdbar-1.1.1.zip` from the [latest release](../../releases/latest),
unzip it and run `./scripts/install.sh`. Until releases are notarized by Apple, macOS asks once:
choose **System Settings → Privacy & Security → Open Anyway**. You can check
that a download was built by this repo's CI with
`gh attestation verify Clawdbar-1.1.1.zip --repo theDeviser/clawdbar`.
</details>

## Make it yours

Open **Settings** from the Clawd icon in the menu bar, or hold the mascot on the
Touch Bar. A full-size preview shows your bar as you change it:

- Turn widgets on or off and drag them into any order.
- Choose limit labels: time left (`3h`), reset time (`4:30`) or the window (`5h`).
- Pick a mascot and outfit, and preview every mood.
- Sounds: small chirps when Claude finishes or needs you while you're in another app (default), always, or off.
- **Cutscenes & Seasons:** which cutscene plays when idle and after how long, the winter theme, and a button to play any cutscene now.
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
**Have a character of your own?** You don't need to draw pixels: attach a
picture to a [New mascot](https://github.com/theDeviser/clawdbar/issues/new?template=mascot.yml)
request. Claude draws three versions and posts every mood on the issue, and the
one you pick ships in the next release with your name on it. Made one already?
[Donate it](CONTRIBUTING.md#donate-a-mascot).

<p align="center"><img src="docs/assets/mascot-moods.png" alt="Clawd's moods, in plain, winter and propeller outfits, and Sparky" width="100%"></p>

## Cutscenes

### While your agent works: Clawd's side project

Claude works on yours; Clawd works on his. Once a task has run for 30 seconds,
the status text keeps a fixed width (longer lines are cut short), the timer
stays on the right, and in the gap between them a small Clawd walks in from the
right and builds a little town: **one block for every tool call**, stone walls,
a door, a window, the roof row by row, a chimney, then a tree, a lamp, a fence
and the next cabin. He mirrors what Claude is doing: a hammer while it edits or
runs commands, a blueprint while it reads or searches, "…" while it thinks.
Every so often the finished cabins throw a party, and Clawd keeps working:
*"In this town, everyone parties… and I lay bricks." "HUSS HUSS" "HUSS!"*

When Claude finishes, the windows light up and Clawd turns to wave: **"Your
turn!"**, and the bar hands back to the status and the done chime. A permission
request or a question cuts straight to the buttons; tap the town to peek at the
status for 15 seconds. The town is kept between tasks (just a count on your
Mac), so it grows as you work together. Background music: **"Numbers" by
Temporex** (Settings → Sounds → Side project music, with its own volume). Settings → Cutscenes & Seasons → While Claude works sets when
it starts, or turns it off.

### When Claude is idle

While Claude is idle, a short pixel-art cutscene plays where the status sits,
using all the room the limits leave. Most have several endings: watch every one on the
[Cutscenes page](https://thedeviser.github.io/clawdbar/cutscenes.html), or play any of them from
Settings → Cutscenes & Seasons → Try a cutscene.

| Cutscene | When | What happens | Made by |
|---|---|---|---|
| **Clawd's side project** | While Claude works | Clawd builds a town, a block per tool call, and hands back with "Your turn!". | [@theDeviser](https://github.com/theDeviser) |
| **Parade** | Any time | Tempo drums the cast across the bar over falling confetti. | [@theDeviser](https://github.com/theDeviser) |
| **Duel** | Any time; a **rematch** when two sessions finish within a minute | Ref's call, a VS close-up on the eyes, taunts, three clashes, then a bow or a K.O. Rarely, **Clawd Max**: the fallen fighter hits a usage reset, his tokens climb into the billions and a beam settles it. **Clawd Max: Special edition** is the same ending with voice clips licensed from Toei Animation. The score is kept. | [@theDeviser](https://github.com/theDeviser) |
| **Limit boss** | Your 5-hour limit passes 80% | The limit climbs out of its bar as a monster as big as your usage, hits back with a 429, and shrinks into a clock showing your real reset time. | [@theDeviser](https://github.com/theDeviser) |
| **The heist** | Late at night | One cookie, a laser grid and a guard's torch. Three endings: getaway, caught, fortune. | [@theDeviser](https://github.com/theDeviser) |
| **Sleigh ride** | 1 Dec – 6 Jan | Reindeer and sleigh bells, a snowman waving by the pines, a present tossed onto the path, and a take-off over the tree. | [@theDeviser](https://github.com/theDeviser) |

**Got a cutscene in you? No Touch Bar needed.** Two ways, on the [Contribute page](https://thedeviser.github.io/clawdbar/contribute.html):
[Pitch it](https://github.com/theDeviser/clawdbar/issues/new?template=scene.yml) (the beats, the twist,
how it plays with the bar). Just an idea? Choose "The maintainer" and it's assigned to the
maintainer and built for the next release, credited to you. Or build it: run
`/clawdbar-scene` in Claude Code, preview with `make scene-preview SCENE=<id>` in your browser,
and Claude opens the pull request.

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

Cutscenes have their own effects (clashes, hits, the K.O. bell), played softly,
from free CC0 packs by Kenney, qubodup and artisticdude
([credits](Resources/Sounds/CREDITS.md)). The duel's **Clawd Max: Special
edition** adds two voice clips, © Toei Animation and used with their
permission; they aren't covered by the MIT licence. Settings → Sounds → Cutscene
sounds turns just those off.

Clawd's side project plays **"Numbers" by Temporex** softly in the background.
The song is Temporex's original work, used only as background music; all
rights stay with Temporex and it isn't covered by the MIT licence. Settings →
Sounds → Side project music turns it off, and Side project sounds turns off
the "HUSS HUSS, HUSS!" clip.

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

## For the love of open source and the Touch Bar community

The Touch Bar shipped on MacBook Pros from 2016 to 2020, and on the 13-inch M1
and M2 models, then quietly left. If you still have one, you're in a small,
loyal crowd, and Clawdbar is a love letter to that strip of glass: it finally
has something worth glancing at.

It's free, MIT-licensed and built in the open. Every mascot and cutscene idea
that ships is credited to the person who made or pitched it, on the website and
in the release notes. Pitch one, draw one, fix a typo: it all counts.

## FAQ

**How do I see Claude Code on my MacBook Pro's Touch Bar?**
Install Clawdbar (`brew install clawdbar && clawdbar-setup`, see [Install](#install)).
It connects to Claude Code's hooks, so the bar shows what Claude is doing as soon as a session starts.

**Which Claude Code setups work?** Claude Code in the terminal, Cursor, VS Code,
Windsurf and VSCodium. Talk (dictation) works in Cursor, VS Code and the terminal.

**Can I see my Claude usage limits on the Touch Bar?** Yes: the 5-hour and weekly
limits, as bars or rings, with time to reset. They come from the usage cache Claude
Code keeps on your Mac.

**Does Clawdbar send my data anywhere?** No. The app has no network code, never reads
your prompts or conversations, and CI fails any change that adds network access.

**Is it free?** Yes, free and open source under the MIT License.

**I don't have a Touch Bar. Can I still try it?** The [website](https://thedeviser.github.io/clawdbar/)
runs a live copy of the bar in your browser, and you can pitch or build cutscenes without one.
The app itself needs a Touch Bar MacBook Pro (2016–2022) on macOS 12 or later.

## Contributing

Code, docs, mascots and cutscenes are all welcome. See [CONTRIBUTING.md](CONTRIBUTING.md).
If Clawdbar made you smile, **[star the repo](https://github.com/theDeviser/clawdbar)**:
it's how other Touch Bar owners find it.

<a href="https://github.com/theDeviser/clawdbar/graphs/contributors"><img src="https://contrib.rocks/image?repo=theDeviser/clawdbar" alt="Contributors"></a>

## License

MIT, see [LICENSE](LICENSE).

*Clawdbar is an independent project, not affiliated with or endorsed by Anthropic. "Claude", "Claude Code" and Clawd are trademarks of Anthropic, PBC. See [NOTICE](NOTICE).*
