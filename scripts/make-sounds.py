#!/usr/bin/env python3
"""Synthesises Clawdbar's sound cues into Resources/Sounds/*.wav.

Original, tiny and soft: each cue is timed to its interaction (a tap is a
tick, "done" is a rising chirp). These use no samples.
    python3 scripts/make-sounds.py

Only the app's own chirps are made here. The scene effects (ignite, clash,
whoosh, hit, ko, powerup, alarm, buzz, sparkle) are CC0 recordings listed in
Resources/Sounds/CREDITS.md; this script never writes those files.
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


CUES = {
    "tap": tone(1900, 1700, 28, vol=0.35, decay=9),
    "talk-start": tone(620, 940, 95, vol=0.4, harmonic=0.25, decay=3),
    "talk-stop": tone(940, 620, 95, vol=0.4, harmonic=0.25, decay=3),
    "attention": tone(660, 660, 85, vol=0.5, harmonic=0.35) + gap(45) + tone(880, 880, 110, vol=0.5, harmonic=0.35),
    "done": tone(523, 523, 70, vol=0.4, harmonic=0.2) + tone(659, 659, 70, vol=0.4, harmonic=0.2)
            + tone(784, 800, 140, vol=0.45, harmonic=0.2, decay=4),
    "rest": tone(784, 523, 260, vol=0.35, harmonic=0.15, decay=3),
}

os.makedirs(OUT, exist_ok=True)
for name, samples in CUES.items():
    path = os.path.join(OUT, name + ".wav")
    with wave.open(path, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, s)) * 32767)) for s in samples))
    print(f"wrote {os.path.relpath(path)} ({len(samples) * 1000 // RATE} ms)")
