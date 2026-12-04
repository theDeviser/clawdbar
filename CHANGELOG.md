# Changelog

All notable changes to this project are documented here.
The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and
the project uses [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

How it works: every change people will notice goes under **Unreleased** in the
same pull request. A release moves those entries under a new version heading,
and tagging `vX.Y.Z` makes CI publish a GitHub Release whose notes are that
section.

## [Unreleased]

## [0.2.0] - 2026-12-04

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
- **Settings sidebar responds to clicks:** the section list is now made of plain buttons, so one click always switches section.
- **Much lighter on battery:** animations (mascot, snow, parade) now share one clock that stops whenever the bar isn't on screen. Before, they kept drawing in the background at about 5% CPU all day; now it's 0% when hidden and about 3.5% while showing, with half the snow redraws. Memory stays around 13–22 MB: 40 rounds of hiding and showing the bar added under 1 MB, and quiet sessions (and their timers) are now released instead of piling up.
- **Busy sessions show again:** a chat left idle ("Claude is waiting for your input") no longer outranks sessions that are working, so the bar follows whichever session is busy. Sessions closed without ending fade out after 20 minutes of silence.

## [0.1.0] - 2026-12-01

First public release.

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
