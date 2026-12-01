#!/usr/bin/env python3
"""Checks Clawdbar mascot sprite files, with the same rules as the
clawdbar-mascot skill. Run by CI on every community mascot:

    python3 scripts/check-mascot.py mascots/*/sprite.json
    python3 scripts/check-mascot.py --summary out.md mascots/*/sprite.json   # + a preview
"""
import json
import re
import sys

MOODS = {"idle", "thinking", "working", "building", "alert", "happy", "listening", "resting"}


def check(path):
    errs = []
    try:
        d = json.load(open(path))
    except (OSError, ValueError) as e:
        return [f"can't read JSON: {e}"]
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
