#!/usr/bin/env python3
"""Generates docs/assets/demo.svg — a 15 s looping, animated top view of a
MacBook keyboard with Clawdbar running on the Touch Bar (plus a magnified
callout). Pure SVG + CSS keyframes, so it plays inside a GitHub README.

Every animation shares one 15 s clock (no delays), so any moment can be
frozen for review by pausing all animations at a negative delay.

    python3 scripts/make-demo.py            # writes docs/assets/demo.svg
"""
import os

T = 15.0                       # loop length, seconds
FONT = "-apple-system, BlinkMacSystemFont, 'SF Pro Text', 'Helvetica Neue', Arial, sans-serif"
CORAL, INK, WHITE, GREY = "#D77757", "#1F1A17", "#FFFFFF", "#B8B8B8"
AMBER, RED, GREEN, TRACK, SANTA = "#FFC233", "#FF453A", "#30D158", "#3D3D3D", "#D92729"

css, defs = [], []
_uid = [0]


def pct(t):
    return f"{max(0.0, min(t, T)) / T * 100:.3f}%"


def anim(changes, prop="opacity", timing="step-end"):
    """Returns a class name animating `prop` through (time, value) changes."""
    _uid[0] += 1
    name = f"a{_uid[0]}"
    frames = " ".join(f"{pct(t)}{{{prop}:{v}}}" for t, v in changes)
    css.append(f"@keyframes {name}{{{frames} 100%{{{prop}:{changes[-1][1]}}}}}")
    css.append(f".{name}{{animation:{name} {T}s {timing} infinite}}")
    return name


def visible(spans):
    """Class that shows an element only during the given (start, end) spans."""
    ch = [(0, 0)]
    for a, b in spans:
        if a <= 0:
            ch[0] = (0, 1)
        else:
            ch.append((a, 1))
        ch.append((b, 0))
    return anim(sorted(ch))


def slots(start, end, step, frames):
    """Cycles through frame keys over [start, end) → {key: [spans]}."""
    out, t, i = {}, start, 0
    while t < end - 1e-6:
        out.setdefault(frames[i % len(frames)], []).append((t, min(t + step, end)))
        t += step
        i += 1
    return out


def merge(*maps):
    out = {}
    for m in maps:
        for k, v in m.items():
            out.setdefault(k, []).extend(v)
    return out


# ── Clawd (same geometry as ClawdSprite.swift: 22×12 grid, 2.5 pt/px) ──────
def clawd(eyes="ahead", arms="out", lift=0, dx=0, dy=0, file=False, hat=False,
          marks=(), mark_color=GREY, bang=False, sparkle=0):
    px, ox, u = [], 68, 2.5

    def f(x, y, w=1, h=1, c=CORAL, ddx=dx, ddy=dy):
        px.append(f'<rect x="{ox + (x + ddx) * u:.1f}" y="{30 - (y + ddy + h) * u:.1f}" '
                  f'width="{w * u:.1f}" height="{h * u:.1f}" fill="{c}"/>')
    if dy > 0:
        f(8, 0, 5, 1, TRACK, 0, 0)
    for x, side in [(4, 1), (6, 1), (14, 2), (16, 2)]:
        if lift != side:
            f(x, 1)
    f(4, 2, 13, 6)
    if arms == "up":
        f(3, 4); f(2, 5, 1, 2); f(17, 4); f(18, 5, 1, 2)
    else:
        f(2, 3, 2, 1); f(17, 3, 2, 1)
    if file:
        f(19, 2, 3, 4, WHITE); f(20, 3, 1, 2, TRACK)
    eye = {"ahead": (7, 13), "left": (6, 12), "right": (8, 14)}
    if eyes in eye:
        for x in eye[eyes]:
            f(x, 4, 1, 2, INK)
    elif eyes == "closed":
        f(7, 4, 1, 1, INK); f(13, 4, 1, 1, INK)
    if hat:
        f(5, 8, 11, 1, WHITE); f(6, 9, 9, 1, SANTA); f(8, 10, 7, 1, SANTA)
        f(11, 11, 5, 1, SANTA); f(16, 9, 2, 2, WHITE); f(15, 10, 1, 1, SANTA)
    for x, y, tilde in marks:
        if tilde:
            f(x, y, 1, 1, mark_color, 0, 0); f(x + 1, y + 1, 1, 1, mark_color, 0, 0); f(x + 2, y, 1, 1, mark_color, 0, 0)
        else:
            f(x, y, 1, 1, mark_color, 0, 0)
    if bang:
        f(20, 6, 1, 4, AMBER, 0, 0); f(20, 4, 1, 1, AMBER, 0, 0)
    if sparkle:
        a = sparkle == 1
        f(1 if a else 0, 9 if a else 8, 1, 1, AMBER, 0, 0)
        f(19 if a else 20, 8 if a else 10, 1, 1, GREEN, 0, 0)
    return "".join(px)


FRAMES = {
    "idle": clawd(), "right": clawd(eyes="right"), "left": clawd(eyes="left"), "blink": clawd(eyes="closed"),
    "think1": clawd(eyes="left", marks=[(17, 9, False)]),
    "think2": clawd(eyes="right", marks=[(17, 10, False), (19, 10, True)]),
    "work1": clawd(arms="out", file=True, lift=1), "work2": clawd(arms="out", file=True, lift=2, dx=1),
    "alert1": clawd(arms="up", bang=True), "alert2": clawd(arms="up", bang=True, dy=2),
    "happy1": clawd(arms="up", eyes="closed", sparkle=1), "happy2": clawd(arms="up", eyes="closed", dy=2, sparkle=2),
    "whappy1": clawd(arms="up", eyes="closed", hat=True, sparkle=1),
    "whappy2": clawd(arms="up", eyes="closed", hat=True, dy=1, sparkle=2),
    "wlisten1": clawd(hat=True, marks=[(18, 5, True)], mark_color=RED),
    "wlisten2": clawd(hat=True, dy=1, marks=[(18, 5, True), (19, 7, True)], mark_color=RED),
    "widle": clawd(hat=True),
}
CLAWD_TIMELINE = merge(
    {"idle": [(0, 0.8), (1.75, 2.0)], "right": [(0.8, 1.2)], "left": [(1.2, 1.6)], "blink": [(1.6, 1.75)]},
    slots(2.0, 3.2, 0.4, ["think1", "think2"]),
    slots(3.2, 5.0, 0.27, ["work1", "work2"]),
    slots(5.0, 7.6, 0.3, ["alert1", "alert2", "alert1", "alert1"]),
    slots(7.6, 10.0, 0.27, ["work1", "work2"]),
    slots(10.0, 12.0, 0.3, ["happy1", "happy2"]),
    slots(12.0, 12.4, 0.2, ["whappy1", "whappy2"]),
    slots(12.4, 14.6, 0.4, ["wlisten1", "wlisten2"]),
    {"widle": [(14.6, 15.0)]},
)


def text(x, y, s, size=14, color=WHITE, weight=600, anchor="start", cls=""):
    c = f' class="{cls}"' if cls else ""
    return (f'<text{c} x="{x}" y="{y}" font-family="{FONT}" font-size="{size}" font-weight="{weight}" '
            f'fill="{color}" text-anchor="{anchor}">{s}</text>')


def touch_bar():
    """The whole 1004×30 pt Touch Bar, as an SVG group body."""
    g = ['<rect width="1004" height="30" rx="5" fill="#000"/>']
    # macOS close button
    g.append('<circle cx="22" cy="15" r="11" fill="#5A5A5A"/>'
             '<path d="M17.5 10.5l9 9M26.5 10.5l-9 9" stroke="#111" stroke-width="2.2" stroke-linecap="round"/>')
    # Clawd frames
    for key, spans in CLAWD_TIMELINE.items():
        g.append(f'<g class="{visible(spans)}">{FRAMES[key]}</g>')

    # Talk button (44 pt, mic icon only): idle vs listening (pulsing record dot)
    mic = ('<rect x="150" y="7" width="6" height="10" rx="3" fill="#fff"/>'
           '<path d="M147.5 14a5.5 5.5 0 0 0 11 0M153 19.5v3.5" stroke="#fff" stroke-width="1.6" fill="none" stroke-linecap="round"/>')
    g.append(f'<g class="{visible([(0, 5.0), (7.6, 12.4), (14.6, 15)])}"><rect x="131" y="0" width="44" height="30" rx="6" fill="#3B3B3B"/>{mic}</g>')
    g.append(f'<g class="{visible([(12.4, 14.6)])}"><rect x="131" y="0" width="44" height="30" rx="6" fill="#8F2B21"/>'
             f'<circle class="{anim([(12.4, 1), (12.9, 0.45), (13.4, 1), (13.9, 0.45), (14.4, 1)])}" cx="153" cy="15" r="5" fill="#fff"/></g>')

    # Status text (normal mode)
    status = [("Ready", GREY, 0, 2.0), ("Pondering…", WHITE, 2.0, 3.2), ("Reading AppDelegate.swift", WHITE, 3.2, 5.0),
              ("Running npm test", WHITE, 7.6, 10.0)]
    for s, color, a, b in status:
        g.append(text(185, 20, s, 14, color, cls=visible([(a, b)])))
    # The mic shows only a dot while listening; the status says so, with the time.
    g.append(text(185, 20, "Done", 14, GREEN, cls=visible([(10.0, 12.4), (14.6, 15.0)])))
    g.append(text(185, 20, "Listening…", 14, WHITE, cls=visible([(12.4, 14.6)])))
    g.append(text(266, 20, "1s", 12, GREY, 400, cls=visible([(12.4, 13.5)])))
    g.append(text(266, 20, "2s", 12, GREY, 400, cls=visible([(13.5, 14.6)])))
    # Turn timer: whole seconds since the prompt (2.0 s), then frozen at "Done"
    for n in range(1, 9):
        a, b = 2.0 + n - 1, 2.0 + n
        if a >= 5.0 and b <= 7.6:
            continue
        x = 271 if a < 3.2 else (378 if a < 5.0 else 316)
        g.append(text(x, 20, f"{n}s", 12, GREY, 400, cls=visible([(a, min(b, 10.0))])))
    g.append(text(229, 20, "8s", 12, GREY, 400, cls=visible([(10.0, 12.4), (14.6, 15.0)])))

    # Limits (normal mode)
    bars = f'<g class="{visible([(0, 5.0), (7.6, 15)])}">'
    bars += text(494, 19.5, "3h", 12, GREY, anchor="end") + f'<rect x="498" y="11.5" width="30" height="7" rx="3.5" fill="{TRACK}"/>'
    bars += (f'<rect class="{anim([(0, 10.2), (7.6, 10.2), (10.0, 15.6)], "width", "linear")} '
             f'{anim([(0, "#BDD423"), (7.6, "#BDD423"), (10.0, "#FFD20A")], "fill", "linear")}" '
             f'x="498" y="11.5" width="10.2" height="7" rx="3.5" fill="#BDD423"/>')
    for v, a, b in [("34%", 0, 8.2), ("40%", 8.2, 8.8), ("46%", 8.8, 9.4), ("52%", 9.4, 15)]:
        bars += text(532, 20, v, 13, WHITE, 500, cls=visible([(a, b)]))
    bars += text(612, 19.5, "2d", 12, GREY, anchor="end") + f'<rect x="616" y="11.5" width="30" height="7" rx="3.5" fill="{TRACK}"/>'
    bars += (f'<rect class="{anim([(0, 6.3), (8.8, 6.3), (10.0, 7.2)], "width", "linear")}" '
             f'x="616" y="11.5" width="6.3" height="7" rx="3.5" fill="#87D337"/>')
    for v, a, b in [("21%", 0, 9.4), ("24%", 9.4, 15)]:
        bars += text(650, 20, v, 13, WHITE, 500, cls=visible([(a, b)]))
    g.append(bars + "</g>")

    # Permission mode
    perm = f'<g class="{visible([(5.0, 7.6)])}">' + text(133, 20, "Allow Bash?", 14, AMBER)
    for n in range(4, 7):
        perm += text(232, 20, f"{n}s", 12, GREY, 400, cls=visible([(5.0 + (n - 4) * 0.87, 5.0 + (n - 3) * 0.87)]))
    for x, w, label, fill in [(395, 92, "Allow Once", "#B8553A"), (494, 108, "Always Allow", "#3B3B3B"), (609, 74, "Reject", "#8F2B21")]:
        perm += f'<rect x="{x}" y="0" width="{w}" height="30" rx="6" fill="{fill}"/>' + text(x + w / 2, 20, label, 14, WHITE, 500, "middle")
    g.append(perm + "</g>")

    # Snow (winter flourish, last 3 s)
    snow = f'<g class="{visible([(12.0, 15)])}">'
    import random
    rng = random.Random(7)
    for _ in range(28):
        x, d, r, o = rng.uniform(60, 690), rng.uniform(1.6, 3.0), rng.choice([0.8, 1.0, 1.25]), rng.uniform(0.25, 0.5)
        k = f"s{_uid[0]}_{_}"
        css.append(f"@keyframes {k}{{from{{transform:translateY(-4px)}}to{{transform:translateY(34px)}}}}"
                   f".{k}{{animation:{k} {d:.2f}s linear infinite;animation-delay:-{rng.uniform(0, d):.2f}s}}")
        snow += f'<circle class="{k}" cx="{x:.1f}" cy="0" r="{r}" fill="#fff" opacity="{o:.2f}"/>'
    g.append(snow + "</g>")

    # Finger taps (Allow Once, then press-and-hold Talk)
    for cx, a, b in [(441, 6.6, 7.4), (153, 12.2, 14.7)]:
        g.append(f'<g class="{visible([(a, b)])}"><circle cx="{cx}" cy="15" r="13" fill="#fff" opacity="0.28"/>'
                 f'<circle cx="{cx}" cy="15" r="13" fill="none" stroke="#fff" stroke-opacity="0.7" stroke-width="1.5"/></g>')

    # Control Strip
    g.append('<rect x="702" y="0" width="302" height="30" rx="5" fill="#2A2A2C"/>'
             '<path d="M716 9l-5 6 5 6" stroke="#fff" stroke-width="2" fill="none" stroke-linecap="round"/>'
             '<circle cx="760" cy="15" r="4.5" fill="#fff"/>'
             + "".join(f'<rect x="759.2" y="5" width="1.6" height="3" rx=".8" fill="#fff" transform="rotate({a} 760 15)"/>' for a in range(0, 360, 45)) +
             '<path d="M818 11h4l6-5v18l-6-5h-4z" fill="#fff"/><path d="M832 10a7 7 0 0 1 0 10" stroke="#fff" stroke-width="1.6" fill="none"/>'
             '<path d="M884 11h4l6-5v18l-6-5h-4z" fill="#fff"/><path d="M898 9l10 12" stroke="#fff" stroke-width="1.6"/>'
             '<circle cx="968" cy="15" r="9" fill="url(#siri)"/>')
    return "".join(g)


# US MacBook Pro keycaps, as printed: two-tier symbols on the number row,
# capital letters, lowercase modifier words (with ⇥ ⇪ ⇧ where Apple prints them).
# Each key: (legend, width in key units). A tuple legend = (upper, lower).
KEY_ROWS = [
    [(("~", "`"), 1)] + [((u, d), 1) for u, d in zip("!@#$%^&*()", "1234567890")]
    + [(("_", "–"), 1), (("+", "="), 1), ("delete", 1.5)],
    [("tab", 1.5)] + [(c, 1) for c in "QWERTYUIOP"] + [(("{", "["), 1), (("}", "]"), 1), (("|", "\\"), 1)],
    [("caps lock", 1.8)] + [(c, 1) for c in "ASDFGHJKL"] + [((":", ";"), 1), (('"', "'"), 1), ("return", 1.8)],
    [("shift", 2.3)] + [(c, 1) for c in "ZXCVBNM"] + [(("<", ","), 1), ((">", "."), 1), (("?", "/"), 1), ("shift", 2.3)],
]
LEGEND = "#D8D8DC"


def keyboard():
    """Top view of the MacBook deck: esc · Touch Bar · Touch ID, then keys."""
    from html import escape
    k = ['<rect x="80" y="300" width="1040" height="420" rx="26" fill="#2B2C30"/>',
         '<rect x="80" y="300" width="1040" height="420" rx="26" fill="url(#deck)"/>']
    k.append('<rect x="118" y="324" width="56" height="28" rx="5" fill="#141416"/>' + text(146, 343, "esc", 11, "#8E8E93", 500, "middle"))
    k.append('<rect x="1030" y="324" width="52" height="28" rx="5" fill="#141416"/><circle cx="1056" cy="338" r="8" fill="none" stroke="#2E2E31" stroke-width="2"/>')
    y, left, right, gap, h = 362, 118, 1082, 7.2, 54
    for r, row in enumerate(KEY_ROWS):
        unit = (right - left - gap * (len(row) - 1)) / sum(w for _, w in row)
        x = left
        for i, (legend, units) in enumerate(row):
            w = unit * units
            k.append(f'<rect x="{x:.1f}" y="{y}" width="{w:.1f}" height="{h}" rx="6" fill="#141416"/>')
            if isinstance(legend, tuple):
                up, down = (escape(t) for t in legend)
                k.append(text(f"{x + w / 2:.1f}", y + 22, up, 13, LEGEND, 400, "middle")
                         + text(f"{x + w / 2:.1f}", y + 41, down, 13, LEGEND, 400, "middle"))
            elif len(legend) == 1:
                k.append(text(f"{x + w / 2:.1f}", y + 33, escape(legend), 17, LEGEND, 400, "middle"))
            else:
                # Modifier words sit low, toward the outer edge.
                on_left = i == 0
                tx = x + 9 if on_left else x + w - 9
                k.append(text(f"{tx:.1f}", y + h - 9, legend, 11, LEGEND, 400, "start" if on_left else "end"))
            x += w + gap
        y += h + 7
    k.append('<rect x="80" y="560" width="1040" height="160" fill="url(#fade)"/>')
    return "".join(k)


bar = touch_bar()
captions = [
    (0.0, 2.0, "A Claude Code session starts — Clawd is ready"),
    (2.0, 5.0, "Live status: what Claude is thinking and doing"),
    (5.0, 7.6, "Permission prompts become one tap"),
    (7.6, 10.0, "Plan limits: how full, and how long until each resets"),
    (10.0, 12.0, "Done — Clawd celebrates"),
    (12.0, 15.0, "Hold the mic to dictate · winter theme in December"),
]
cap = "".join(text(600, 52, s, 24, WHITE, 600, "middle", visible([(a, b)])) for a, b, s in captions)

# Callout shows bar x 0…700 pt at 1.6×; the laptop shows the full bar at 0.82×.
svg = f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1200 540" width="1200" height="540" role="img"
 aria-label="Animated demo: Clawdbar on a MacBook Touch Bar — live status, permission buttons, plan limits, voice and the Clawd mascot">
<title>Clawdbar demo</title>
<defs>
  <linearGradient id="siri" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#5AC8FA"/><stop offset=".5" stop-color="#AF52DE"/><stop offset="1" stop-color="#FF2D55"/></linearGradient>
  <linearGradient id="deck" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity=".06"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></linearGradient>
  <linearGradient id="fade" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#0E0D0C" stop-opacity="0"/><stop offset="1" stop-color="#0E0D0C"/></linearGradient>
  <clipPath id="callout"><rect width="700" height="30" rx="5"/></clipPath>
</defs>
<style>{"".join(css)}</style>
<rect width="1200" height="540" fill="#0E0D0C"/>
{cap}
<g transform="translate(40 96) scale(1.6)"><g clip-path="url(#callout)">{bar}</g></g>
<rect x="38" y="94" width="1124" height="52" rx="9" fill="none" stroke="#3A3A3C" stroke-width="2"/>
<g transform="translate(0 -110)">
{keyboard()}
<g transform="translate(190 324) scale(0.833)" shape-rendering="crispEdges">{bar}</g>
</g>
<path d="M190 214 L40 146 M764 214 L1160 146" stroke="#3A3A3C" stroke-width="1.5" stroke-dasharray="5 6" fill="none"/>
</svg>
'''
out = os.path.join(os.path.dirname(__file__), "..", "docs", "assets", "demo.svg")
with open(out, "w") as fh:
    fh.write(svg)
print(f"wrote {os.path.normpath(out)} ({len(svg) // 1024} KB)")
