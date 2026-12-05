#!/usr/bin/env python3
"""Checks Clawdbar mascot sprite files, with the same rules as the
clawdbar-mascot skill. Run by CI on every community mascot:

    python3 scripts/check-mascot.py mascots/*/sprite.json
    python3 scripts/check-mascot.py --summary out.md mascots/*/sprite.json   # + a preview
"""
import json
import os
import re
import sys

MOODS = {"idle", "thinking", "working", "building", "alert", "happy", "listening", "resting"}


# Text shown in the app and on the website: plain words only, within limits.
TEXT = {"name": 24, "author": 40, "github": 39, "role": 40, "catchphrase": 60, "description": 140, "story": 600}
KEYS = set(TEXT) | {"palette", "fps", "frames"}
MAX_BYTES = 64 * 1024


def check(path):
    errs = []
    try:
        if os.path.getsize(path) > MAX_BYTES:
            return [f"file is over {MAX_BYTES // 1024} KB"]
        d = json.load(open(path))
    except (OSError, ValueError) as e:
        return [f"can't read JSON: {e}"]
    if not isinstance(d, dict):
        return ["the file must be one JSON object"]
    extra = set(d) - KEYS
    if extra:
        errs.append(f"unknown keys {', '.join(sorted(extra))} (allowed: {', '.join(sorted(KEYS))})")
    for k, n in TEXT.items():
        v = d.get(k)
        if v is None:
            continue
        if not isinstance(v, str):
            errs.append(f"\"{k}\" must be text")
        elif len(v) > n:
            errs.append(f"\"{k}\" is {len(v)} characters; max {n}")
        elif re.search(r"[\x00-\x1f\x7f<>]|https?:|www\.|\]\(", v):
            errs.append(f"\"{k}\" must be plain text: no links, HTML or control characters")
    fps = d.get("fps", 4)
    if not isinstance(fps, (int, float)) or isinstance(fps, bool) or not 2 <= fps <= 8:
        errs.append("\"fps\" must be a number from 2 to 8")
    if not isinstance(d.get("palette", {}), dict) or not isinstance(d.get("frames", {}), dict):
        return errs + ["\"palette\" and \"frames\" must be objects"]
    if not str(d.get("name", "")).strip():
        errs.append("add a \"name\"")
    if not str(d.get("author", "")).strip():
        errs.append("add an \"author\" (shown with the credit)")
    gh = d.get("github")
    if gh is not None and not re.fullmatch(r"[A-Za-z0-9](?:[A-Za-z0-9-]{0,38})", str(gh)):
        errs.append(f"\"github\" should be a GitHub username, not {gh!r}")
    pal = d.get("palette", {})
    if not 1 <= len(pal) <= 8:
        errs.append("palette needs 1–8 colours")
    for k, v in pal.items():
        if len(k) != 1 or k == ".":
            errs.append(f"palette key {k!r} must be one character, not '.'")
        if not re.fullmatch(r"#[0-9A-Fa-f]{6}", str(v)):
            errs.append(f"colour {v!r} must be #RRGGBB")
    frames = d.get("frames", {})
    if "idle" not in frames:
        errs.append("an 'idle' mood is required")
    for mood, fl in frames.items():
        if not isinstance(fl, list) or not 1 <= len(fl) <= 8 or not all(
                isinstance(f, list) and all(isinstance(r, str) for r in f) for f in fl):
            errs.append(f"{mood}: 1–8 frames, each a list of text rows")
            continue
        if mood not in MOODS:
            errs.append(f"unknown mood {mood!r} (use {', '.join(sorted(MOODS))})")
        for i, f in enumerate(fl):
            if len(f) > 12:
                errs.append(f"{mood}[{i}] is {len(f)} rows; max 12")
            for r in f:
                if len(r) > 22:
                    errs.append(f"{mood}[{i}] row is {len(r)} wide; max 22")
                bad = {c for c in r if c != "." and c not in pal}
                if bad:
                    errs.append(f"{mood}[{i}] uses {''.join(sorted(bad))}, not in the palette")
    return errs


args = sys.argv[1:]
summary = None
if args[:1] == ["--summary"]:
    summary, args = args[1], args[2:]

failed, report = 0, []
for p in args:
    errs = check(p)
    print(f"{p}: OK" if not errs else f"{p}:\n  " + "\n  ".join(errs))
    failed += bool(errs)
    report.append(f"### {'✅' if not errs else '❌'} `{p}`")
    if errs:
        report += [f"- {e}" for e in errs]
    else:
        d = json.load(open(p))
        report.append(f"**{d['name']}** by {d.get('author')}" + (f" (@{d['github']})" if d.get("github") else "") + f" · {len(d['frames'])} moods")
        report += ["", "Idle, frame 1 (`.` is clear):", "```", *d["frames"]["idle"][0], "```"]
if summary:
    with open(summary, "a") as f:
        f.write("## Mascot check\n\n" + "\n".join(report) + "\n")
sys.exit(1 if failed else 0)
