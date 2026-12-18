#!/usr/bin/env python3
"""Generates all sound effects and the looping theme tune (pure stdlib, wave module).

    python tools/generate_sfx.py
"""
import math
import os
import random
import wave

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SFX = os.path.join(ROOT, "assets", "sfx")
MUSIC = os.path.join(ROOT, "assets", "music")
SR = 22050


# --------------------------------------------------------------------------- synthesis
def write_wav(path, samples, sr=SR):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(sr)
        frames = bytearray()
        for s in samples:
            s = max(-1.0, min(1.0, s))
            frames += int(round(s * 32767)).to_bytes(2, "little", signed=True)
        w.writeframes(bytes(frames))
    print("wrote %-26s %.2fs" % (os.path.relpath(path, ROOT), len(samples) / sr))


def osc_square(phase, duty=0.5):
    return 1.0 if (phase % 1.0) < duty else -1.0


def osc_tri(phase):
    p = phase % 1.0
    return 4.0 * p - 1.0 if p < 0.5 else 3.0 - 4.0 * p


def osc_saw(phase):
    return 2.0 * (phase % 1.0) - 1.0


def osc_sine(phase):
    return math.sin(phase * 2.0 * math.pi)


def tone(freq, dur, wave="square", duty=0.5, vol=0.3, decay=6.0, attack=0.004, freq_end=None, vibrato=0.0, vib_hz=18.0):
    """One note. decay = exponential decay rate (1/s). freq_end glides the pitch."""
    n = int(dur * SR)
    out = []
    phase = 0.0
    f0 = freq
    f1 = freq if freq_end is None else freq_end
    for i in range(n):
        t = i / SR
        f = f0 + (f1 - f0) * (i / max(1, n - 1))
        if vibrato:
            f *= 1.0 + vibrato * math.sin(2 * math.pi * vib_hz * t)
        phase += f / SR
        if wave == "square":
            v = osc_square(phase, duty)
        elif wave == "tri":
            v = osc_tri(phase)
        elif wave == "saw":
            v = osc_saw(phase)
        else:
            v = osc_sine(phase)
        env = min(1.0, t / attack) if attack > 0 else 1.0
        env *= math.exp(-decay * t)
        # tiny fade at the very end to avoid clicks
        env *= min(1.0, (n - i) / (SR * 0.004))
        out.append(v * env * vol)
    return out


def noise(dur, vol=0.3, decay=20.0, seed=7, lp=0.0):
    rng = random.Random(seed)
    n = int(dur * SR)
    out = []
    prev = 0.0
    for i in range(n):
        t = i / SR
        v = rng.uniform(-1.0, 1.0)
        if lp > 0.0:
            prev = prev + lp * (v - prev)
            v = prev
        env = math.exp(-decay * t) * min(1.0, (n - i) / (SR * 0.004))
        out.append(v * env * vol)
    return out


class Track:
    def __init__(self, dur):
        self.n = int(dur * SR)
        self.buf = [0.0] * self.n

    def add(self, start, samples, gain=1.0):
        s = int(start * SR)
        for i, v in enumerate(samples):
            j = s + i
            if 0 <= j < self.n:
                self.buf[j] += v * gain

    def add_wrapped(self, start, samples, gain=1.0):
        """For seamless loops: wrap the tail around to the beginning."""
        s = int(start * SR)
        for i, v in enumerate(samples):
            j = (s + i) % self.n
            self.buf[j] += v * gain

    def finish(self, drive=1.0):
        out = []
        for v in self.buf:
            v *= drive
            out.append(math.tanh(v * 1.1) / 1.1)
        return out


# --------------------------------------------------------------------------- sfx
def sfx_jump():
    t = Track(0.2)
    t.add(0.0, tone(300, 0.16, "square", duty=0.25, vol=0.32, decay=5.0, freq_end=660))
    t.add(0.0, tone(150, 0.16, "tri", vol=0.18, decay=8.0, freq_end=330))
    return t.finish()


def sfx_land():
    t = Track(0.16)
    t.add(0.0, noise(0.1, vol=0.32, decay=34.0, seed=3, lp=0.22))
    t.add(0.0, tone(120, 0.1, "tri", vol=0.35, decay=28.0, freq_end=60))
    return t.finish()


def sfx_gem():
    t = Track(0.42)
    t.add(0.0, tone(987.77, 0.07, "square", duty=0.5, vol=0.22, decay=8.0))
    t.add(0.055, tone(1318.5, 0.3, "square", duty=0.5, vol=0.22, decay=9.0))
    t.add(0.055, tone(1975.5, 0.22, "tri", vol=0.16, decay=11.0))
    t.add(0.055, tone(2637.0, 0.18, "tri", vol=0.08, decay=14.0))
    return t.finish()


def sfx_stomp():
    t = Track(0.2)
    t.add(0.0, noise(0.08, vol=0.34, decay=38.0, seed=11, lp=0.3))
    t.add(0.0, tone(260, 0.14, "square", duty=0.5, vol=0.28, decay=16.0, freq_end=70))
    t.add(0.03, tone(880, 0.1, "square", duty=0.25, vol=0.14, decay=18.0, freq_end=1320))
    return t.finish()


def sfx_hurt():
    t = Track(0.45)
    t.add(0.0, tone(420, 0.34, "square", duty=0.5, vol=0.28, decay=4.5, freq_end=110, vibrato=0.03, vib_hz=26))
    t.add(0.0, tone(210, 0.34, "saw", vol=0.14, decay=5.0, freq_end=55))
    t.add(0.02, noise(0.15, vol=0.16, decay=16.0, seed=5, lp=0.4))
    return t.finish()


def sfx_checkpoint():
    t = Track(0.55)
    t.add(0.0, tone(659.25, 0.22, "tri", vol=0.26, decay=8.0))
    t.add(0.09, tone(880.0, 0.3, "tri", vol=0.26, decay=7.0))
    t.add(0.18, tone(1318.5, 0.3, "tri", vol=0.14, decay=9.0))
    return t.finish()


def sfx_win():
    t = Track(1.5)
    notes = [523.25, 659.25, 783.99, 1046.5, 1318.5, 1568.0, 2093.0]
    for i, f in enumerate(notes):
        st = i * 0.095
        t.add(st, tone(f, 0.34, "square", duty=0.25, vol=0.17, decay=7.0))
        t.add(st, tone(f / 2, 0.34, "tri", vol=0.14, decay=7.0))
    # final chord
    st = 7 * 0.095 + 0.02
    for f, v in ((523.25, 0.14), (659.25, 0.12), (783.99, 0.12), (1046.5, 0.14), (1318.5, 0.08)):
        t.add(st, tone(f, 0.78, "tri", vol=v, decay=3.2))
    t.add(st, tone(130.81, 0.78, "tri", vol=0.24, decay=3.0))
    return t.finish()


# --------------------------------------------------------------------------- music
BPM = 104.0
BEAT = 60.0 / BPM
BARS = 8
LOOP_LEN = BARS * 4 * BEAT

NOTE = {
    "A2": 110.00, "F2": 87.31, "C3": 130.81, "G2": 98.00, "E2": 82.41,
    "A3": 220.00, "C4": 261.63, "D4": 293.66, "E4": 329.63, "G4": 392.00, "A4": 440.00, "B4": 493.88,
    "C5": 523.25, "D5": 587.33, "E5": 659.25, "F5": 698.46, "G5": 783.99, "A5": 880.00,
}


def music_theme():
    t = Track(LOOP_LEN + 0.01)
    # chords per bar: Am Am F F C C G G  (root, chord tones)
    prog = [
        ("A2", ("A3", "C4", "E4")), ("A2", ("A3", "C4", "E4")),
        ("F2", ("F2", "A3", "C4")), ("F2", ("F2", "A3", "C4")),
        ("C3", ("C4", "E4", "G4")), ("C3", ("C4", "E4", "G4")),
        ("G2", ("G2", "B4", "D4")), ("G2", ("G2", "B4", "D4")),
    ]
    for bar, (root, tones) in enumerate(prog):
        t0 = bar * 4 * BEAT
        f = NOTE[root]
        # bass: bouncy root-fifth pattern on beats (eighth-note pickup)
        pattern = [(0.0, f), (1.0, f), (1.5, f * 1.5), (2.0, f), (3.0, f * 2.0 if f * 2.0 < 300 else f)]
        for (b, freq) in pattern:
            t.add_wrapped(t0 + b * BEAT, tone(freq, 0.42 * BEAT, "tri", vol=0.34, decay=5.5, attack=0.008), 0.9)
        # soft offbeat stabs (chord) on the "and" of each beat, very quiet
        for b in (0.5, 1.5, 2.5, 3.5):
            for i, n in enumerate(tones):
                if n in ("F2", "G2"):
                    continue
                t.add_wrapped(t0 + b * BEAT, tone(NOTE[n], 0.22, "square", duty=0.125, vol=0.05, decay=11.0), 0.9)
        # light percussion
        for b in (0.0, 2.0):
            t.add_wrapped(t0 + b * BEAT, tone(95, 0.09, "tri", vol=0.2, decay=28.0, freq_end=45), 0.9)
        for b in (1.0, 3.0):
            t.add_wrapped(t0 + b * BEAT, noise(0.07, vol=0.09, decay=44.0, seed=bar * 10 + int(b), lp=0.5), 0.9)
        for b in (0.5, 1.5, 2.5, 3.5):
            t.add_wrapped(t0 + b * BEAT, noise(0.035, vol=0.04, decay=60.0, seed=bar * 13 + int(b * 2), lp=0.7), 0.9)

    # melody: (bar, beat, length in beats, note)
    melody = [
        (0, 0.0, 0.5, "A5"), (0, 0.5, 0.5, "E5"), (0, 1.0, 0.5, "C5"), (0, 1.5, 0.5, "D5"), (0, 2.0, 1.0, "E5"), (0, 3.0, 0.5, "C5"), (0, 3.5, 0.5, "A4"),
        (1, 0.0, 0.5, "A5"), (1, 0.5, 0.5, "E5"), (1, 1.0, 0.5, "C5"), (1, 1.5, 0.5, "D5"), (1, 2.0, 0.5, "E5"), (1, 2.5, 0.5, "G5"), (1, 3.0, 1.0, "E5"),
        (2, 0.0, 0.5, "A5"), (2, 0.5, 0.5, "F5"), (2, 1.0, 0.5, "C5"), (2, 1.5, 0.5, "D5"), (2, 2.0, 0.5, "E5"), (2, 2.5, 0.5, "F5"), (2, 3.0, 0.5, "E5"), (2, 3.5, 0.5, "C5"),
        (3, 0.0, 0.5, "A5"), (3, 0.5, 0.5, "F5"), (3, 1.0, 1.0, "C5"), (3, 2.0, 0.5, "D5"), (3, 2.5, 0.5, "C5"), (3, 3.0, 1.0, "A4"),
        (4, 0.0, 0.5, "G5"), (4, 0.5, 0.5, "E5"), (4, 1.0, 0.5, "C5"), (4, 1.5, 0.5, "D5"), (4, 2.0, 0.5, "E5"), (4, 2.5, 0.5, "G5"), (4, 3.0, 1.0, "E5"),
        (5, 0.0, 0.5, "G5"), (5, 0.5, 0.5, "E5"), (5, 1.0, 0.5, "C5"), (5, 1.5, 0.5, "D5"), (5, 2.0, 1.0, "E5"), (5, 3.0, 0.5, "G4"), (5, 3.5, 0.5, "A4"),
        (6, 0.0, 0.5, "D5"), (6, 0.5, 0.5, "G5"), (6, 1.0, 0.5, "D5"), (6, 1.5, 0.5, "E5"), (6, 2.0, 0.5, "G5"), (6, 2.5, 0.5, "A5"), (6, 3.0, 1.0, "G5"),
        (7, 0.0, 0.5, "D5"), (7, 0.5, 0.5, "E5"), (7, 1.0, 0.5, "G5"), (7, 1.5, 0.5, "E5"), (7, 2.0, 1.0, "D5"), (7, 3.0, 1.0, "B4"),
    ]
    for (bar, beat, length, name) in melody:
        st = (bar * 4 + beat) * BEAT
        dur = length * BEAT * 0.92
        f = NOTE[name]
        t.add_wrapped(st, tone(f, dur, "square", duty=0.25, vol=0.125, decay=3.2, attack=0.006, vibrato=0.004, vib_hz=5.5))
        t.add_wrapped(st, tone(f * 2, dur * 0.6, "tri", vol=0.035, decay=7.0))
    return t.finish(drive=0.9)


def main():
    write_wav(os.path.join(SFX, "jump.wav"), sfx_jump())
    write_wav(os.path.join(SFX, "land.wav"), sfx_land())
    write_wav(os.path.join(SFX, "gem.wav"), sfx_gem())
    write_wav(os.path.join(SFX, "stomp.wav"), sfx_stomp())
    write_wav(os.path.join(SFX, "hurt.wav"), sfx_hurt())
    write_wav(os.path.join(SFX, "checkpoint.wav"), sfx_checkpoint())
    write_wav(os.path.join(SFX, "win.wav"), sfx_win())
    write_wav(os.path.join(MUSIC, "theme.wav"), music_theme())
    print("music loop length: %.3fs (%d beats @ %.0f bpm)" % (LOOP_LEN, BARS * 4, BPM))


if __name__ == "__main__":
    main()
