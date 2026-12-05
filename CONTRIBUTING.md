# Contributing to Clawdbar

Thanks for helping. This guide covers setup, the code layout, the rules that
keep the bar reliable, and how releases are cut.

## Setup

```sh
xcode-select --install        # Swift toolchain (full Xcode is needed only for universal builds)
make                          # builds build/Clawdbar.app for this Mac's architecture
make install                  # installs it and registers the hooks
```

You need a Touch Bar MacBook Pro to see the bar. Without one you can still
build and run the render checks below.

## Project layout

```
Sources/Clawdbar/
  App/          main.swift, AppDelegate.swift   — wiring: hook events → state → Touch Bar
  Core/         Config, Device, ActivityTracker, — no UI: state, I/O, key events
                PlanUsage, HookServer, KeySender,
                VoiceController
  TouchBar/     TouchBarController,               — the bar: layout, widgets, colours
                TouchBarPresenter, LimitBarView,
                MicButtonView, Palette
    Mascot/     MascotView, ClawdSprite,         — characters, moods, tricks, snow
                SparkySprite, SnowView,
                SceneView + one file per scene   — idle scenes (duel, limit boss, …)
  Settings/     SettingsWindow.swift             — SwiftUI widget list + pickers
hooks/          clawdbar-relay.sh                — Claude Code hook → socket relay
scripts/        install.sh, uninstall.sh, make-demo.py
config/         config.example.json
docs/           website source (page.html, mascots-page.html), site.js,
                scenes.js, llms.txt, robots.txt, sitemap.xml
docs/assets/    banner, animated demo, screenshots
```

## Rules that keep the bar reliable

1. **The bar is one fixed-width item** (`Layout.width`). The Touch Bar doesn't
   shrink items that overflow. It drops them silently. Every widget has a fixed
   size, and only the status title may compress. If you add a widget, add its
   width to the comment in `TouchBarController.swift`, and check the
   all-widgets-on layout still fits with a long status.
2. **Contrast:** text needs at least 4.5:1 and bars at least 3:1 against the
   black bar. Add the ratio next to each colour in `Palette.swift`. Never signal
   with colour alone.
3. **Motion:** respect `Palette.reduceMotion`, so states still read with motion off.
   Sprites draw from a `Frame` (mood, tick, trick, winter). A new mood or trick
   must look right with `still == true`.
4. **Privacy:** no network access, no transcripts, no prompt text, no
   credentials. See [SECURITY.md](SECURITY.md).
5. **No dependencies.** AppKit, SwiftUI and Foundation only.

## Testing a change

There's no XCTest target, because Command Line Tools don't ship XCTest. Before
opening a PR:

- `make` builds with **no warnings**.
- `make lint` passes, if you have `shellcheck`.
- On a Touch Bar Mac, set `"diagnostics": true` and send test events to see
  each state:
  ```sh
  send() { printf '%s' "$1" | nc -U -w1 ~/.clawdbar/clawdbar.sock; }
  send '{"hook_event_name":"UserPromptSubmit","session_id":"t"}'
  send '{"hook_event_name":"PreToolUse","session_id":"t","tool_name":"Read","tool_input":{"file_path":"/a/VeryLongFileNameThatMustTruncate.swift"}}'
  send '{"hook_event_name":"Notification","session_id":"t","message":"Claude needs your permission to use Bash"}'
  send '{"hook_event_name":"Stop","session_id":"t"}'
  screencapture -b ~/Desktop/touchbar.png      # captures the Touch Bar itself
  ```
- Attach Touch Bar screenshots to UI PRs.
- If the bar's look changes, regenerate the README demo with `python3 scripts/make-demo.py`.
  Its geometry mirrors `ClawdSprite.swift`, so update both together.

## Donate a mascot

Community mascots ship inside the app, so everyone can pick them from
Settings → Mascot.

**Easiest: send a picture.** Open a [New mascot](../../issues/new?template=mascot.yml)
issue, drag in an image of your character and say a few words about it. No
code and no pixel art needed:

1. The issue is assigned to the maintainer, who looks at every picture first.
   Anything not work-safe, or not yours to share, is closed without drawing.
2. The maintainer draws it with Claude Code on their own Mac (no AI runs in
   CI): `make mascot-request ISSUE=<n>`, the `mascot-request` skill in
   `.claude/skills/`, then `make mascot-post ISSUE=<n>`, which posts three
   versions with every mood on the issue.
3. Pick one or ask for changes, and the maintainer redraws.
4. The maintainer comments `LGTM v2` (or v1, v3). The **Mascot requests**
   workflow opens a pull request that adds `mascots/<id>/sprite.json` with
   your name, story and credit from the issue, and closes the issue when it
   merges.

One to three pictures of the same character work, e.g. a front and a side
view. Run the same renderer locally with
`make mascot-preview SPRITE=mascots/<id>/sprite.json`.

**Or make it yourself:**

1. **Make it.** Use Settings → **New Mascot…** and the `/clawdbar-mascot`
   command (Claude draws it from your picture), or write `sprite.json` by hand.
   The format is in [`skills/clawdbar-mascot/SKILL.md`](skills/clawdbar-mascot/SKILL.md):
   up to 22 × 12 pixels, 8 colours, and moods `idle`, `thinking`, `working`,
   `alert`, `happy`, `listening` and `resting`.
2. **Try it.** Put it in `~/.clawdbar/mascots/<id>/`, click **Reload**, and
   watch every mood on the stage and on your Touch Bar.
3. **Check it.** Run `make mascots`. CI runs the same check.
4. **Send it in** as a pull request that adds only `mascots/<id>/sprite.json`
   (and, if you like, its CHANGELOG line), with `"name"`, `"author"`, `"github"` (your username) and `"description"`, and for the gallery profile a `"role"`, a `"catchphrase"` and a short `"story"`.

   Either way (request or pull request), the **Mascot check** workflow validates the file, makes sure
   nothing outside that folder changed, and prints a pixel preview in the
   check's summary. PRs are labelled `mascot` automatically. When the check
   is green and a maintainer approves, it's merged and ships in the next
   release. Your avatar appears under "Made by" on the website, and you join
   the contributors wall in the README.

Ground rules:
- **Your own design.** Don't submit other companies' characters, logos or
  brand mascots, or tracings of someone else's art. Clawd-style fan outfits
  live in the app's code, not in `mascots/`.
- **Readable on black:** a bright body and small dark details, like the eyes.
- **Kind and work-safe.**
- Contributions are MIT-licensed, like the rest of the project.

## Cutscenes: pitch one, or build one (no Touch Bar needed)

Cutscenes are the short pixel-art films the bar plays while Claude is idle
(the code calls them scenes: `SceneView`, `make scene-preview`): a stage
about 12 pixels tall that stretches to the room on the bar, comic speech
bubbles, several endings, and the bar itself as a prop (the 5-hour bar
lights up, your mascot watches and reacts). A tap or any Claude update cuts
straight back to work. Made for the MacBook Pro Touch Bar crowd, open to everyone.
There are two ways in ([the website explains both](https://thedeviser.github.io/clawdbar/contribute.html)):

**1. Pitch it, in plain words.** No code, no Touch Bar.
1. Open a [Cutscene pitch](../../issues/new?template=scene.yml): what happens,
   the twist, the lines, the endings. Rough is fine. Under **Who builds it?**
   choose "The maintainer", and the issue is assigned to the maintainer
   automatically.
2. The maintainer replies **LGTM**, usually within a few hours. The Scenes
   workflow labels it `scene: accepted` and `next release`.
3. The maintainer's Claude builds it (`/clawdbar-scene #42`, your issue
   number) and posts a GIF preview in your issue, so you can send notes
   before anything merges.
4. It ships with your name: the pull request says `Idea: @you (#42)`, the
   CHANGELOG line says "idea by @you", and the cutscene's card on the website
   shows your badge.

**2. Build it, with your own Claude.**
1. Fork and clone, then run `/clawdbar-scene` in Claude Code. The skill
   (`skills/clawdbar-scene/SKILL.md`) is the full brief, so you can also
   follow it by hand: one Swift file plus one line in `SceneCatalog.swift`.
2. Watch it with `make scene-preview SCENE=<id>` (no Touch Bar needed).
3. Open the pull request. It's labelled `scene` and `community` and gets a
   preview automatically.

More detail:
- **Preview without a Touch Bar.** `make scene-preview SCENE=duel` writes
  `build/scene-preview/duel.png` (key frames and the Reduce motion still)
  and `duel.gif` (the whole scene), drawn by the app's own code. `SEED=n`
  picks another roll, `ENDING="Clawd Max"` (or its number) a named ending,
  `WIDTH=450` the stage width (about 300 with bars, 450 with rings), and
  `TICKS=90,380` renders just those frames.
  `make scene-videos` records every ending to MP4 with sound (`SCENE=` and `ENDING=` for just one). Every pull request that touches a scene gets the
  same PNG and GIF as a **scene-previews** artifact from the Scenes workflow,
  and `make scene-post ISSUE=42 SCENE=<id>` posts the GIF into the pitch
  (`DRY_RUN=1` shows the comment without posting).
- **Your own characters.** Turn a picture into a mascot (Settings → New
  Mascot, or `/clawdbar-mascot`), add it as `mascots/<id>/sprite.json`, then
  cast it in the scene with `cast("<id>", mood:, x:, tick:)`. Small props are
  drawn right in the scene file.
- **Labels.** Pitches and cutscene pull requests are labelled `scene`
  automatically, and pull requests from anyone but the maintainer also get
  `community`. So `is:pr label:scene is:merged` lists every shipped scene,
  and `is:pr label:scene label:community is:merged` the contributed ones.
  `scene: accepted` and `next release` mark accepted pitches; `shipped` marks
  the ones that merged.

Rules for cutscenes: original only (no characters, names, quotes, music or logos
from films, games or shows, not even paraphrased), bubbles of at most two
short lines (about 28 characters each), nothing flashing faster than three times a second, text 4.5:1 and
shapes 3:1 on black, a still frame that reads under Reduce motion, and no
network or file access.

## Commits and pull requests

- Use [Conventional Commits](https://www.conventionalcommits.org/): `feat:`, `fix:`, `docs:`, `refactor:`, `chore:`.
- Keep each PR to one change, and add a line under `## [Unreleased]` in `CHANGELOG.md`.
- Every PR needs a review, and CI must pass.

## Releasing (maintainers)

1. Move the `[Unreleased]` entries into a new `## [X.Y.Z] - YYYY-MM-DD` section, and bump `VERSION` and `Resources/Info.plist`.
2. Commit with `chore(release): vX.Y.Z`, tag it with `git tag vX.Y.Z`, and push the tag.
3. The **Release** workflow builds a universal package (`arm64` + `x86_64`) and attaches the zip and `.sha256` to a GitHub Release, using the CHANGELOG section as the notes.
4. **Sign and notarize.** It's needed for downloads to open without warnings, and requires an Apple Developer ID:
   ```sh
   make release ARCHS="arm64 x86_64" SIGN_IDENTITY="Developer ID Application: NAME (TEAMID)"
   xcrun notarytool submit dist/Clawdbar-X.Y.Z.zip --keychain-profile notary --wait
   xcrun stapler staple dist/Clawdbar-X.Y.Z/Clawdbar.app   # then re-zip
   ```
   The CI workflow does this automatically once the `MACOS_*` secrets are configured.
