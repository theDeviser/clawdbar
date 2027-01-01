# Changelog

All notable changes to this project are documented here.
The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and
the project uses [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

How it works: every change people will notice goes under **Unreleased** in the
same pull request. A release moves those entries under a new version heading,
and tagging `vX.Y.Z` makes CI publish a GitHub Release whose notes are that
section.

## [Unreleased]

### Added

- Website: a 55-second **trailer** on the home page, where Clawd leaves the chat box and moves into the Touch Bar. It plays on the page itself, with no outside player.

### Changed

- Website: it now lives at [clawdbar.vedansh.cv](https://clawdbar.vedansh.cv/). Old links forward to it. The footer links to the maker's site.

## [1.1.1] - 2026-12-06

A fix for the side project's music, and a blog and a 404 page for the website.

### Added

- Website: a **Blog & posts** page (in the footer) for write-ups, launch posts and videos, starting with "Claude Code on the Touch Bar: how Clawdbar works".
- Website: a 404 page where Clawd searches the bar for the missing page, then offers three Touch Bar buttons: Take me home, Watch a cutscene, Report link.

### Changed

- Website: the footer now reads "Built with ♥ and Claude Code", with the pixel heart in place of the word.
- README: current Touch Bar screenshots, with the limit rings and Clawd's town.

### Fixed

- The side project's music no longer goes quiet for good after the first "HUSS HUSS, HUSS!"; it now carries on right after the clip, as intended.

## [1.1.0] - 2026-12-06

Clawdbar 1.1: while your agent works, Clawd keeps you company. He builds a little town on the bar, with music; mascots can now be requested with just a picture; and the limit rings are the default.

### Added
- **Clawd's side project: while your agent works, Clawd keeps you company.** Once a task has run 30 seconds, the status keeps a fixed width, the timer stays, and between them Clawd walks in and builds a little town, one block for every tool call: a hammer while Claude edits or runs commands, a blueprint while it reads, "…" while it thinks. Now and then the town parties while Clawd works ("In this town, everyone parties… and I lay bricks." "HUSS HUSS" "HUSS!", with its own sound). When Claude finishes, the lights come on and he waves: "Your turn!", then the bar hands back. A permission request cuts straight to the buttons, and a tap shows the status for 15 seconds. The town is kept between tasks. Settings → Cutscenes & Seasons → While Claude works (after 15 s, 30 s or 1 min, or off); also in the menu and Try a cutscene.
- **Background music** for the side project: "Numbers" by Temporex, the artist's original work (Settings → Sounds → Side project music; never when Sounds is Off). It plays softly by default, with its own volume slider, and a separate **Side project sounds** switch turns the "HUSS HUSS" "HUSS!" and the cheer on or off, even mid-build.
- **Mascot requests:** attach a picture of your character to a New mascot issue, no code needed. Send one to three pictures of the same character. The maintainer checks every picture, then draws three pixel versions with Claude Code and posts every mood of each on the issue; the maintainer's `LGTM v2` turns the chosen one into a pull request with your name, story and credit. `make mascot-preview` renders any sprite file the same way.

- **Website:** a new footer on every page, and Contact, Special mentions (credits for licensed audio) and DMCA pages.

### Changed
- New installs show the limits as **rings with a legend of time left and percent used** (`3h 42%` · `Sat 12%`), which leaves the most room for the status and the side project. Existing settings are kept.
- **Safer contributions:** pull requests that touch workflows, scripts, hooks, the build or the app's core get a `security: review` label and a failing **Guard** check until the maintainer reviews them; `CODEOWNERS` asks for the maintainer's review on everything. The mascot check now rejects unknown keys, links and HTML in mascot text, and oversized files, and the privacy guard also checks that the hook relay talks only to Clawdbar's local socket.

### Fixed
- The website's demo bar played its cutscene garbled, over and over, when the site was opened from disk (`file://`).

## [1.0.0] - 2026-12-05

Clawdbar 1.0: idle scenes become cutscenes, the duel gets its biggest ending yet (in two cuts), and the limit rings get a legend you choose.

### Added
- **Cutscenes:** the new name for the short pixel-art films the bar plays while Claude is idle, in the menu, in Settings and on the website. Your settings carry over.
- **Clawd Max**, the duel's rare ending (it replaces Golden mode). Red wins and walks away, the bar dims, a gong strikes: "NOT. DONE. YET." Blue hits a **LIMIT RESET** button, his tokens climb to "100,000,000,000 TOKENS", he powers up gold and fires a charged "CONTEXT CANNON" beam. Red is **DEPRECATED.**, and blue does a short victory dance. About 57 seconds, with its own sounds.
- **Clawd Max: Special edition**, the same ending with two voice clips licensed from Toei Animation: red's "Nani?!" as the tokens start rising around blue, and "Omae wa mou shindeiru" over the charge, ending just as the beam fires. The clips are © Toei Animation, used with their permission (see `Resources/Sounds/CREDITS.md`). The original Clawd Max keeps its own sounds.
- **VS breaker:** in the duel's close-up, a lightning seam splits the two fighters' eyes and a gold "VS" lands on it with its own sting.
- **Every ending, on demand:** Settings → Try a cutscene plays a random ending, or pick one from a cutscene's menu (Duel: Draw, Blue K.O., Red K.O., Clawd Max, Clawd Max: Special edition; Heist: Getaway, Caught, Fortune; Limit boss: Reset clock, Last word). A Stop button ends it.
- **Ring legend options** (Settings → Touch Bar → Ring legend): time left (`3h` for the 5-hour limit and `Sat` for the week, switching to hours on the reset day), reset times (`4:30` · `Mon 23:27`), or time left with the percentage used (`3h 42%` · `Sat 12%`).
- **Your own sounds:** put a file named after a cue in `~/.clawdbar/sounds/` (for example `gong.wav` or `beam.mp3`) and your Mac plays it instead of the built-in one. Nothing leaves your Mac.
- **Pitch just the idea:** the cutscene pitch form asks who builds it. Choose the maintainer and the issue is assigned automatically, built for the next release and credited to you.
- **Website:** a Cutscenes page where every ending plays in a live preview bar (with sound, play and pause, and every limits style), a Contribute page, a FAQ, and a demo bar on the home page that cycles the limits styles and the mascots.
- For contributors: `make scene-videos` records every cutscene and ending to MP4 with sound (`SCENE=` and `ENDING=` for just one), and `make scene-preview` takes `ENDING=`, `WIDTH=` and `TICKS=`.

### Changed
- **Rings:** the outer ring is now the 5-hour limit and the inner ring the week. "Rings + numbers" is now **Rings + legend**.
- **Sleigh ride:** snowy pines line the stage at any width, leaving the middle open, a snowman by the path waves back at Clawd, and sleigh bells ring as the team arrives and leaves.
- **Speech bubbles keep clear of the characters:** each one sits in free space beside its speaker, on whichever side is closer, and floats over someone lying down rather than hiding anyone.
- **Cutscenes use the room on the bar:** each plays once through (longer endings get their full length), on a stage that stretches to whatever the limit bars or rings leave free.

### Fixed
- Switching **Play in** (Preview ↔ Touch Bar) in Settings, or starting a cutscene in the other place, now stops the one that was playing and its sounds. Closing Settings stops the preview's cutscene.

## [0.2.1] - 2026-12-04

Two new scenes, the duel filmed like a showdown, limit rings, and scenes anyone can pitch without a Touch Bar.

### Added
- **Two new scenes:**
  - **Limit boss:** a meter monster climbs out of your 5-hour bar, as tall as your real usage. It boasts about your percentage and counters Clawd's charge with a "429". Clawd gets back up with a coffee ("Cache hit."), and three hits light up the real bar. The boss shrinks into a clock that shows your real reset time. It turns up by itself once per 5-hour window when you pass 80%.
  - **The heist:** a night-time cookie job with laser beams, a guard robot sweeping a torch, and a cookie jar. There are three endings: a clean getaway that ducks behind the limit bars, getting caught and sharing the cookie, or a fortune cookie with advice.
- **The duel is filmed like a showdown:** the referee calls the fight, there's a close-up on both fighters' eyes, a taunt and a reply in speech bubbles, and faster clashes. It has four endings: a draw, a K.O. either way (with a freeze-frame and the winner's line), or the rare **Golden mode**, where the fallen Clawd rises glowing gold: "This is the power of the Clawd."
- **Rematch:** when two Claude sessions finish within a minute of each other, the duel plays as a rematch. The bar keeps a running score ("Rematch · Blue 3 – Red 2") on this Mac.
- **Your mascot watches the show:** during a scene, the mascot in its slot turns to watch the stage and reacts to the big moments: it jumps at a hit, hides its eyes at a close call, and spins at a win.
- **Choose the idle scene:** Settings → Scenes & Seasons → Idle scene picks one scene, or Take turns.
- **Scenes** submenu in the menu bar, with every scene.
- **Comic-style dialogue:** characters speak in small white speech bubbles with a tail pointing at the speaker and an outline in their colour. Narration sits in a small amber caption box, and big moments get one outlined word ("K.O.", "429"). The text is sized to match the mascots.
- **Scene sound effects:** blades igniting, clashes, hits, K.O., the power-up, the heist alarm, and more. They come from free CC0 sound packs by Kenney, qubodup and artisticdude, credited in `Resources/Sounds/CREDITS.md`. They play when Sounds is Always, or for a scene you start yourself (unless Sounds is Off).
- **Contribute a scene without a Touch Bar:**
  - pitch an idea with the new Scene issue form; once the maintainer replies **LGTM**, it's picked up for the next release, built, and a GIF preview is posted in the issue
  - or build it with your own Claude using the `/clawdbar-scene` skill
  - `make scene-preview SCENE=<id>` renders a contact sheet and a GIF of any scene
  - pull requests get a preview automatically and are labelled `scene` (and `community` for contributors). The person who pitched the idea is credited on the website and in the release notes
- **Scenes page** on the website, with creator and idea badges on every scene.
- **Limit rings:** Settings → Touch Bar → Limits style can show both plan limits as one small dial instead of two bars. The inner ring is the 5-hour limit and the outer ring is the week, and each fills clockwise. Choose **Rings + numbers** for a "5h 42% / 7d 12%" legend, or **Rings** for the dial alone. A ring turns dashed at 90%, and tapping the dial reads out both resets. Scenes get the room the bars freed up.
- **Scene sounds** switch in Settings → Sounds, to keep the scene effects off while other sounds stay on.

### Changed
- **Try a scene** in Settings plays in the preview pane by default. Switch **Play in** to Touch Bar to see it on the bar itself.
- **Talk is now a mic button:** a 44 pt icon instead of a 70 pt "Talk" button. While you dictate it shows a pulsing record dot, and the status text says "Listening…" with the time.
- **Tighter limit bars:** each label sits right next to its bar, and the bars are narrower, which leaves more room for the status text and scenes.
- **Lighter speech-bubble outlines,** equally thin all the way round.
- The Settings window no longer puts its own controls on the Touch Bar, so Clawdbar's bar stays as it is while you edit.

### Fixed
- **The bar no longer shifts left while Settings is open.** macOS hides the bar's ✕ while Clawdbar itself is in front; Clawdbar now fills that space, so nothing moves.
- **Settings sidebar responds to clicks:** the section list is now made of plain buttons, so one click always switches section.

## [0.2.0] - 2026-12-04

Idle scenes arrive, the bar follows parallel agents, any picture becomes a mascot, and Settings is redesigned.

### Added
- **Scenes:** when nothing's happening the bar now takes turns between three shows over the status area, and the menu can start each one. Any Claude update, a tap, a permission prompt or dictation ends a scene at once.
  - **Sleigh ride** (1 Dec – 6 Jan): four reindeer pull Clawd's sledge along a snowy path while the bar's snow keeps falling. They stop, Clawd turns to wave at you, tosses a present onto the path, and the team takes off over a twinkling Christmas tree. Late at night Clawd looks drowsy.
  - **Duel**: a hooded Clawd with a blue blade meets a visored one with a red blade: three clashes, a blade lock, then they switch off, bow and walk off together.
  - With Reduce motion, each scene shows a single still frame.
- **Scenes on the website:** the mascots page has a Scenes section and the home page a strip, both playing frames exported from the app's own drawing code.
- **Parallel agents:** the status counts subagents Claude runs at once ("3 agents · Reading AppDelegate.swift"), keeps showing background agents after Claude's turn ends ("1 agent working"), and says Done when the last one finishes. The installer now adds the `SubagentStop` hook.
- **Instant custom mascots:** New Mascot now turns your picture into pixel art on your Mac, ready to use at once. It finds the subject (transparent or plain backgrounds work best), crops to it, fits it to the bar and keeps up to 7 colours that read on black. Claude's `/clawdbar-mascot` is now an optional upgrade to hand-drawn frames.
- **Every mood for every mascot:** moods a mascot doesn't draw itself are acted out automatically: thought puffs, a working bob, sparks, a hop with "!", confetti, sound waves, and a dimmed nap with "z".
- **Start Parade** in the menu bar menu: the parade marches for 30 seconds right away (a tap ends it sooner). Permission prompts and dictation still take over.
- **Changelog on the website:** a What's new page, linked from every page's footer and built from this file whenever the site is published.
- **New mascot gallery layout:** a roster of small cards that all act out the same mood together, and a spotlight on the one you pick with every mood side by side, outfits for Clawd, and a link to share (e.g. `mascots.html#tempo`).
- **Picture rules, stated up front:** PNG, JPEG, HEIC, WebP, GIF or TIFF, at least 64 px, up to 25 MB. WebP is newly accepted, and unreadable or too-small pictures get a clear message.

### Changed
- **Settings redesigned:** sections in a sidebar (Touch Bar, Mascot, Scenes & Seasons, Sounds, Advanced), the live bar preview pinned at the top, and each section scrolling on its own. The window now fits your screen, can be resized and remembers its size, so nothing runs off the bottom any more. Scenes & Seasons can play the parade, sleigh ride or duel on your Touch Bar right away.

### Security
- **Keys only go to Claude's window:** Allow, Always Allow, Reject and Esc now press keys only when the app in front is one of your editors or terminals and, when known, the very app the Claude session runs in. Before, a tap typed into whatever app was in front.
- **Diagnostics logs are private:** `events.log` and `voice.log` in `~/.clawdbar` are now readable by you only, like the rest of that folder.

### Fixed
- **Much lighter on battery:** animations (mascot, snow, parade) now share one clock that stops whenever the bar isn't on screen. Before, they kept drawing in the background at about 5% CPU all day; now it's 0% when hidden and about 3.5% while showing, with half the snow redraws. Memory stays around 13–22 MB: 40 rounds of hiding and showing the bar added under 1 MB, and quiet sessions (and their timers) are now released instead of piling up.
- **Busy sessions show again:** a chat left idle ("Claude is waiting for your input") no longer outranks sessions that are working, so the bar follows whichever session is busy. Sessions closed without ending fade out after 20 minutes of silence.

## [0.1.0] - 2026-12-01

First public release: Claude Code's live status, plan limits, one-tap permissions, Talk and Clawd on the Touch Bar.

### On the Touch Bar
- **Live status** from Claude Code hooks: rotating thinking words, the tool in plain words ("Editing LimitBarView.swift"), a turn timer, and a summary when done ("Done · 3 files edited"). After a minute it settles back to Ready.
- **Several sessions:** each is tracked on its own, and the one that needs you comes first. Tap the status for the project, default model, mode and effort; it also brings that session's window forward.
- **Plan limits:** 5-hour and weekly bars with time to reset (`3h`, `2d`), or the reset time, or the window name (your choice). Tap for the exact time. Near the limit the bar is striped. Numbers nothing has refreshed for 30 minutes are dimmed and say how old they are.
- **Limit breaks:** when a limit runs out, the mascot naps, the bar counts down to the reset, and suggests something to do away from the screen.
- **One-tap permissions:** Allow Once, Always Allow and Reject.
- **Talk:** tap or hold to dictate in Cursor, VS Code, Windsurf and the terminal. While dictating the bar shows Listening…, Transcribing… and Ready to send, with **Send** and **Clear** buttons. Keys only go to the app where dictation started.
- **Model widget** (optional): your default model, with the session's mode or effort.

### Mascots
- **Clawd** acts out what Claude is doing. He carries files while it reads, hammers while it edits, celebrates with confetti when done and naps at the limit. In the morning he has coffee, and late at night he gets drowsy.
- **Tap** for a reaction that fits the moment, or a trick when nothing's happening. **Swipe** to switch mascot (only the mascot moves). **Hold** for Settings.
- **Outfits:** seasonal Santa hat with snow (1 Dec – 6 Jan), propeller beanie and lollipop, headphones, chef's hat. **Sparky** is an alternative character.
- **Idle parade:** after a while with nothing happening, the mascots march across the bar in single file over falling confetti, led by **Tempo**, a new drum-major mascot who drums in time with Claude.
- **Name your mascot** in Settings, or keep its own name. The bar uses your name when you swipe to it.
- **Custom mascots:** Settings → New Mascot saves a brief from your picture, and `/clawdbar-mascot <name>` in Claude Code draws it. **Community mascots** ship with the app (Tempo and Sunny so far), each with a profile (role, catchphrase, backstory) shown in the mascot gallery on the website.

### Settings and the Mac
- **Settings** with a full-size live preview: drag widgets into any order, pick mascot and outfit on a 3× stage with every mood, and choose sounds. An **Advanced** page holds token counts, the idle parade, usage age and diagnostics.
- **Sounds:** small original chirps for "needs you", "done" and "limit reached". By default they play only while you're in another app.
- **Token counts** (opt-in): the last session in the current project and today's total, from the numbers Claude Code saves. Nothing is read from conversations.
- **Menu bar:** live status, limits, the default model, a Show on Touch Bar switch, and an Accessibility warning with a fix.
- **App icon:** Clawd on a little Touch Bar.

### Install and trust
- **Homebrew:** `brew install clawdbar && clawdbar-setup` builds on your Mac, so there's no security prompt and no Apple account needed. The installer finds every Claude Code surface (terminal, Cursor, VS Code, Windsurf, VSCodium, the Claude app), sets up Talk where it can work, and backs up every file it edits.
- **Privacy:** no network code. The hook relay strips events to what the bar shows (no prompt text, file contents or full paths). CI fails any change that adds network, transcript or credential access, and runs CodeQL, a secret scan and the mascot check. Releases carry signed build provenance.
- **Accessibility:** contrast checked against black, warnings never rely on colour alone, and Reduce motion is honoured throughout.
