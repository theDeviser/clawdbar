#!/usr/bin/env python3
"""Synthesises Clawdbar's sound cues into Resources/Sounds/*.wav.

Original, tiny and soft: each cue is timed to its interaction (a tap is a
tick, "done" is a rising chirp). These use no samples.
    python3 scripts/make-sounds.py

Only the app's own chirps (and the duel's heartbeat, gong and VS sting, and
…) are made here. The scene effects (ignite, clash,
whoosh, hit, ko, powerup, alarm, buzz, sparkle) are CC0 recordings listed in
Resources/Sounds/CREDITS.md, and omae/nani are licensed voice clips; this
script never writes those files.
"""
import math, os, struct, wave

RATE = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "Resources", "Sounds")


def tone(f0, f1, ms, vol=0.5, harmonic=0.0, attack=4, decay=6.0):
    """A sine glide f0→f1 with a fast attack and exponential decay."""
    n = int(RATE * ms / 1000)
    out, phase = [], 0.0
    for i in range(n):
        t = i / n
        f = f0 + (f1 - f0) * t
        phase += 2 * math.pi * f / RATE
        env = min(1.0, i / (RATE * attack / 1000)) * math.exp(-decay * t)
        out.append(vol * env * (math.sin(phase) + harmonic * math.sin(2 * phase)) / (1 + harmonic))
    return out


def gap(ms):
    return [0.0] * int(RATE * ms / 1000)


def heartbeat():
    """Lub-dub: two low thumps whose pitch falls, then a short tail."""
    out = [0.0] * int(0.75 * RATE)
    for t0, f0, amp in [(0.0, 62, 0.5), (0.2, 52, 0.36)]:
        ph = 0.0
        for i in range(int(0.16 * RATE)):
            t = i / RATE
            ph += 2 * math.pi * f0 * (1 - 0.45 * t / 0.16) / RATE
            env = min(1, t / 0.006) * math.exp(-t * 28)
            out[int(t0 * RATE) + i] += amp * env * (math.sin(ph) + 0.25 * math.sin(2 * ph))
    tail = int(0.65 * RATE)
    for i in range(tail, len(out)):
        out[i] *= (len(out) - i) / (0.1 * RATE)
    return out


def gong(base=98.0, dur=1.45):
    """Inharmonic partials with a slow shimmer and a long decay."""
    parts = [(1.0, 1.0, 1.6), (1.483, 0.55, 2.4), (1.932, 0.42, 3.0), (2.546, 0.28, 3.8), (2.98, 0.2, 4.6), (4.08, 0.12, 6.0)]
    out = []
    for i in range(int(dur * RATE)):
        t = i / RATE
        s = sum(a * math.exp(-t * d) * math.sin(2 * math.pi * base * r * t * (1 + 0.002 * math.sin(2 * math.pi * 3 * t)))
                for r, a, d in parts) * min(1, t / 0.012)
        if t > dur - 0.35:
            s *= (dur - t) / 0.35
        out.append(s)
    peak = max(abs(x) for x in out)
    return [x / peak * 0.42 for x in out]


def versus(dur=1.1):
    """The VS breaker: a rising noise swish that slams into a low boom
    with a bright metallic ring on top."""
    import random
    rnd = random.Random(7)
    out, lp, swish = [], 0.0, 0.28
    for i in range(int(dur * RATE)):
        t = i / RATE
        s = 0.0
        if t < swish:                                   # filtered noise, brightening as it rises
            a = 0.02 + 0.25 * (t / swish) ** 2
            lp += a * (rnd.uniform(-1, 1) - lp)
            s += 1.4 * lp * (t / swish) ** 1.5
        else:
            k = t - swish
            s += 0.9 * math.exp(-k * 9) * math.sin(2 * math.pi * (70 - 25 * min(1, k / 0.3)) * k)   # the boom
            s += 0.5 * math.exp(-k * 60) * rnd.uniform(-1, 1)                                     # the crack
            s += sum(a * math.exp(-k * d) * math.sin(2 * math.pi * f * k)
                     for f, a, d in [(523, 0.22, 4.5), (784, 0.16, 5.5), (1176, 0.1, 7), (1661, 0.06, 9)])  # the ring
        out.append(s)
    for i in range(int(0.2 * RATE)):
        out[-1 - i] *= i / (0.2 * RATE)
    peak = max(abs(x) for x in out)
    return [x / peak * 0.6 for x in out]


CUES = {
    "tap": tone(1900, 1700, 28, vol=0.35, decay=9),
    "talk-start": tone(620, 940, 95, vol=0.4, harmonic=0.25, decay=3),
    "talk-stop": tone(940, 620, 95, vol=0.4, harmonic=0.25, decay=3),
    "attention": tone(660, 660, 85, vol=0.5, harmonic=0.35) + gap(45) + tone(880, 880, 110, vol=0.5, harmonic=0.35),
    "done": tone(523, 523, 70, vol=0.4, harmonic=0.2) + tone(659, 659, 70, vol=0.4, harmonic=0.2)
            + tone(784, 800, 140, vol=0.45, harmonic=0.2, decay=4),
    "rest": tone(784, 523, 260, vol=0.35, harmonic=0.15, decay=3),
    "heartbeat": heartbeat(),   # Clawd Max: while red walks away
    "gong": gong(),             # Clawd Max: "NOT. DONE. YET."
    "versus": versus(),         # the duel's close-up: the VS breaker
}

os.makedirs(OUT, exist_ok=True)
for name, samples in CUES.items():
    path = os.path.join(OUT, name + ".wav")
    with wave.open(path, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, s)) * 32767)) for s in samples))
    print(f"wrote {os.path.relpath(path)} ({len(samples) * 1000 // RATE} ms)")
