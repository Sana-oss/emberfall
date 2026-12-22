#!/usr/bin/env python3
"""Generates all Emberfall music loops and sound effects (pure stdlib, wave module).

    python Tools/generate_audio.py

Outputs 22.05 kHz mono 16-bit WAV files to Audio/Music and Audio/SFX.
Everything is deterministic: re-running rewrites byte-identical assets.
"""
import math
import os
import random
import wave

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MUSIC = os.path.join(ROOT, "Audio", "Music")
SFX = os.path.join(ROOT, "Audio", "SFX")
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
    print("wrote %-32s %.2fs" % (os.path.relpath(path, ROOT), len(samples) / sr))


def osc_square(phase, duty=0.5):
    return 1.0 if (phase % 1.0) < duty else -1.0


def osc_tri(phase):
    p = phase % 1.0
    return 4.0 * p - 1.0 if p < 0.5 else 3.0 - 4.0 * p


def osc_saw(phase):
    return 2.0 * (phase % 1.0) - 1.0


def osc_sine(phase):
    return math.sin(phase * 2.0 * math.pi)


def tone(freq, dur, wave="square", duty=0.5, vol=0.3, decay=6.0, attack=0.004,
         freq_end=None, vibrato=0.0, vib_hz=18.0):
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


# --------------------------------------------------------------------------- note helpers
_OFFSETS = {
    "C": 0, "C#": 1, "Db": 1, "D": 2, "D#": 3, "Eb": 3, "E": 4, "F": 5,
    "F#": 6, "Gb": 6, "G": 7, "G#": 8, "Ab": 8, "A": 9, "A#": 10, "Bb": 10, "B": 11,
}
_FREQ = {}


def nf(name):
    """Note name -> frequency, e.g. 'A4' = 440.0, 'C#5', 'Bb2'."""
    if name not in _FREQ:
        if len(name) == 3:
            pitch, octave = name[:2], int(name[2])
        else:
            pitch, octave = name[:1], int(name[1])
        midi = 12 * (octave + 1) + _OFFSETS[pitch]
        _FREQ[name] = 440.0 * (2.0 ** ((midi - 69) / 12.0))
    return _FREQ[name]


def semitones(root, semis):
    return nf(root) * (2.0 ** (semis / 12.0))


# --------------------------------------------------------------------------- music helpers
def bass_line(t, beat, bar, root, pattern, wave="tri", vol=0.3, decay=5.5, gain=0.9):
    """pattern: list of (beat_offset, semitone_offset, duration_beats)."""
    t0 = bar * 4 * beat
    for (pos, semis, dur_beats) in pattern:
        f = semitones(root, semis)
        t.add_wrapped(
            t0 + pos * beat,
            tone(f, dur_beats * beat, wave, vol=vol, decay=decay, attack=0.006),
            gain,
        )


def stab(t, beat, bar, positions, chord, dur=0.22, wave="square", duty=0.125,
         vol=0.05, decay=11.0, gain=0.9):
    t0 = bar * 4 * beat
    for pos in positions:
        for name in chord:
            t.add_wrapped(
                t0 + pos * beat,
                tone(nf(name), dur, wave, duty=duty, vol=vol, decay=decay, attack=0.004),
                gain,
            )


def pad(t, beat, bar, chord, wave="saw", vol=0.035, gain=0.8):
    t0 = bar * 4 * beat
    for name in chord:
        t.add_wrapped(
            t0,
            tone(nf(name), 4.0 * beat * 0.98, wave, vol=vol, decay=0.35, attack=0.12),
            gain,
        )


def arp(t, beat, bar, seq, step=0.25, wave="square", duty=0.125, vol=0.04,
        decay=10.0, gain=0.9):
    t0 = bar * 4 * beat
    steps = int(round(4.0 / step))
    for i in range(steps):
        name = seq[i % len(seq)]
        t.add_wrapped(
            t0 + i * step * beat,
            tone(nf(name), step * beat * 0.9, wave, duty=duty, vol=vol, decay=decay),
            gain,
        )


def melody(t, beat, notes, wave="square", duty=0.25, vol=0.13, decay=3.2,
           gain=1.0, octave_tri=0.035, vibrato=0.004, vib_hz=5.5):
    for (bar, pos, length, name) in notes:
        st = (bar * 4 + pos) * beat
        dur = length * beat * 0.92
        f = nf(name)
        t.add_wrapped(
            st,
            tone(f, dur, wave, duty=duty, vol=vol, decay=decay, attack=0.006,
                 vibrato=vibrato, vib_hz=vib_hz),
            gain,
        )
        if octave_tri > 0:
            t.add_wrapped(st, tone(f * 2.0, dur * 0.6, "tri", vol=octave_tri, decay=7.0), gain)


def kick(t, beat, pos, gain=1.0, vol=0.22):
    t.add_wrapped(pos * beat, tone(95, 0.09, "tri", vol=vol, decay=28.0, freq_end=45), gain)


def snare(t, beat, pos, seed=1, gain=1.0, vol=0.11):
    t.add_wrapped(pos * beat, noise(0.08, vol=vol, decay=40.0, seed=seed, lp=0.5), gain)
    t.add_wrapped(pos * beat, tone(190, 0.05, "tri", vol=vol * 0.6, decay=30.0), gain)


def hat(t, beat, pos, seed=1, gain=1.0, vol=0.04):
    t.add_wrapped(pos * beat, noise(0.03, vol=vol, decay=70.0, seed=seed, lp=0.75), gain)


def build_music(bpm, bars, composer, drive=0.9):
    beat = 60.0 / bpm
    loop_len = bars * 4 * beat
    t = Track(loop_len)
    composer(t, beat, bars)
    return t.finish(drive=drive), loop_len


# --------------------------------------------------------------------------- music tracks
def music_title():
    bpm, bars = 84.0, 8
    prog = [
        ("D3", ("D4", "F4", "A4")), ("Bb2", ("D4", "F4", "Bb4")),
        ("F2", ("C4", "F4", "A4")), ("C3", ("C4", "E4", "G4")),
        ("D3", ("D4", "F4", "A4")), ("Bb2", ("D4", "F4", "Bb4")),
        ("G2", ("D4", "G4", "Bb4")), ("A2", ("C#4", "E4", "A4")),
    ]

    def compose(t, beat, _bars):
        for bar, (root, chord) in enumerate(prog):
            t0 = bar * 4 * beat
            # slow, breathing bass
            for pos, semis, dur in ((0.0, 0, 1.8), (2.0, 0, 1.3), (3.5, 7, 0.5)):
                t.add_wrapped(
                    t0 + pos * beat,
                    tone(semitones(root, semis), dur * beat, "tri", vol=0.3, decay=2.2, attack=0.02),
                    0.9,
                )
            # soft shimmering arpeggio (eighth notes)
            arp(t, beat, bar, chord + (chord[0],), step=0.5, wave="tri", vol=0.055,
                decay=4.0, gain=0.85)
            # distant bell chord on beat 1
            for name in chord:
                t.add_wrapped(
                    t0,
                    tone(nf(name) * 2.0, 2.4 * beat, "sine", vol=0.022, decay=2.8, attack=0.01),
                    0.9,
                )
            # gentle brushed hats
            for pos in (0.5, 1.5, 2.5, 3.5):
                hat(t, beat, pos + bar * 4, seed=bar * 17 + int(pos * 2), vol=0.022)
            if bar in (3, 7):
                kick(t, beat, t0 / beat + 2.0, vol=0.12)

        notes = [
            (0, 0.0, 1.0, "D5"), (0, 1.0, 0.5, "E5"), (0, 1.5, 0.5, "F5"), (0, 2.0, 1.0, "A5"), (0, 3.0, 1.0, "G5"),
            (1, 0.0, 1.0, "F5"), (1, 1.0, 0.5, "E5"), (1, 1.5, 0.5, "D5"), (1, 2.0, 1.5, "F5"), (1, 3.5, 0.5, "E5"),
            (2, 0.0, 1.0, "F5"), (2, 1.0, 0.5, "G5"), (2, 1.5, 0.5, "A5"), (2, 2.0, 1.0, "C6"), (2, 3.0, 1.0, "A5"),
            (3, 0.0, 1.5, "G5"), (3, 1.5, 0.5, "E5"), (3, 2.0, 1.0, "E5"), (3, 3.0, 1.0, "D5"),
            (4, 0.0, 1.0, "D5"), (4, 1.0, 0.5, "E5"), (4, 1.5, 0.5, "F5"), (4, 2.0, 1.0, "A5"), (4, 3.0, 1.0, "D6"),
            (5, 0.0, 1.0, "C6"), (5, 1.0, 0.5, "Bb5"), (5, 1.5, 0.5, "A5"), (5, 2.0, 1.5, "F5"), (5, 3.5, 0.5, "G5"),
            (6, 0.0, 1.0, "G5"), (6, 1.0, 0.5, "A5"), (6, 1.5, 0.5, "Bb5"), (6, 2.0, 1.0, "D6"), (6, 3.0, 1.0, "Bb5"),
            (7, 0.0, 1.0, "A5"), (7, 1.0, 0.5, "G5"), (7, 1.5, 0.5, "E5"), (7, 2.0, 1.0, "E5"), (7, 3.0, 1.0, "C#5"),
        ]
        melody(t, beat, notes, wave="tri", duty=0.5, vol=0.19, decay=1.6, gain=1.0, octave_tri=0.0, vibrato=0.005, vib_hz=5.0)
        melody(t, beat, notes, wave="square", duty=0.125, vol=0.045, decay=2.2, gain=1.0, octave_tri=0.0, vibrato=0.005, vib_hz=5.0)

    return build_music(bpm, bars, compose, drive=0.85)


def music_mossbrook():
    bpm, bars = 112.0, 8
    prog = [
        ("C3", ("C4", "E4", "G4")), ("G2", ("B3", "D4", "G4")),
        ("A2", ("A3", "C4", "E4")), ("F2", ("A3", "C4", "F4")),
        ("C3", ("C4", "E4", "G4")), ("G2", ("B3", "D4", "G4")),
        ("F2", ("A3", "C4", "F4")), ("G2", ("B3", "D4", "G4")),
    ]

    def compose(t, beat, _bars):
        for bar, (root, chord) in enumerate(prog):
            bass_line(t, beat, bar, root, [
                (0.0, 0, 0.42), (1.0, 0, 0.42), (1.5, 7, 0.3),
                (2.0, 0, 0.42), (3.0, 0, 0.42), (3.5, 7, 0.3),
            ], wave="tri", vol=0.32, decay=6.0, gain=0.92)
            # bouncy offbeat chord stabs
            stab(t, beat, bar, (0.5, 1.5, 2.5, 3.5), chord, dur=0.16, wave="square",
                 duty=0.125, vol=0.05, decay=13.0, gain=0.9)
            # soft arpeggio layer
            arp(t, beat, bar, chord, step=0.5, wave="tri", vol=0.04, decay=6.0, gain=0.85)
            for pos in (0.0, 2.0):
                kick(t, beat, bar * 4 + pos, vol=0.2)
            for pos in (1.0, 3.0):
                snare(t, beat, bar * 4 + pos, seed=bar * 11 + int(pos), vol=0.075)
            for pos in (0.5, 1.5, 2.5, 3.5):
                hat(t, beat, bar * 4 + pos, seed=bar * 13 + int(pos * 2), vol=0.038)

        notes = [
            (0, 0.0, 0.5, "E5"), (0, 0.5, 0.5, "G5"), (0, 1.0, 0.5, "C6"), (0, 1.5, 0.5, "G5"), (0, 2.0, 1.0, "E5"), (0, 3.0, 0.5, "D5"), (0, 3.5, 0.5, "E5"),
            (1, 0.0, 0.5, "D5"), (1, 0.5, 0.5, "G5"), (1, 1.0, 0.5, "B5"), (1, 1.5, 0.5, "G5"), (1, 2.0, 1.0, "D5"), (1, 3.0, 1.0, "B4"),
            (2, 0.0, 0.5, "C5"), (2, 0.5, 0.5, "E5"), (2, 1.0, 0.5, "A5"), (2, 1.5, 0.5, "E5"), (2, 2.0, 1.0, "C5"), (2, 3.0, 0.5, "E5"), (2, 3.5, 0.5, "A5"),
            (3, 0.0, 0.5, "F5"), (3, 0.5, 0.5, "A5"), (3, 1.0, 0.5, "C6"), (3, 1.5, 0.5, "A5"), (3, 2.0, 1.0, "F5"), (3, 3.0, 1.0, "A5"),
            (4, 0.0, 0.5, "G5"), (4, 0.5, 0.5, "E5"), (4, 1.0, 0.5, "C5"), (4, 1.5, 0.5, "E5"), (4, 2.0, 1.0, "G5"), (4, 3.0, 0.5, "E5"), (4, 3.5, 0.5, "G5"),
            (5, 0.0, 0.5, "A5"), (5, 0.5, 0.5, "G5"), (5, 1.0, 0.5, "D5"), (5, 1.5, 0.5, "G5"), (5, 2.0, 1.0, "B5"), (5, 3.0, 1.0, "G5"),
            (6, 0.0, 0.5, "A5"), (6, 0.5, 0.5, "C6"), (6, 1.0, 0.5, "A5"), (6, 1.5, 0.5, "F5"), (6, 2.0, 1.0, "C5"), (6, 3.0, 0.5, "D5"), (6, 3.5, 0.5, "E5"),
            (7, 0.0, 0.5, "D5"), (7, 0.5, 0.5, "G5"), (7, 1.0, 0.5, "B5"), (7, 1.5, 0.5, "D6"), (7, 2.0, 1.0, "B5"), (7, 3.0, 1.0, "G5"),
        ]
        melody(t, beat, notes, wave="square", duty=0.25, vol=0.115, decay=3.0, gain=1.0)

    return build_music(bpm, bars, compose, drive=0.9)


def music_interior():
    bpm, bars = 92.0, 8
    prog = [
        ("F2", ("F3", "A3", "C4")), ("D3", ("D4", "F4", "A4")),
        ("Bb2", ("D4", "F4", "Bb4")), ("C3", ("E4", "G4", "C5")),
        ("F2", ("F3", "A3", "C4")), ("A2", ("C4", "E4", "A4")),
        ("Bb2", ("D4", "F4", "Bb4")), ("C3", ("E4", "G4", "C5")),
    ]

    def compose(t, beat, _bars):
        for bar, (root, chord) in enumerate(prog):
            t0 = bar * 4 * beat
            # warm half-note bass
            for pos, dur in ((0.0, 1.7), (2.0, 1.5)):
                t.add_wrapped(
                    t0 + pos * beat,
                    tone(nf(root), dur * beat, "tri", vol=0.26, decay=2.0, attack=0.02),
                    0.9,
                )
            # music-box arpeggio
            arp(t, beat, bar, chord + (chord[1],), step=0.5, wave="tri", vol=0.06,
                decay=5.0, gain=0.85)
            # soft chord pad
            pad(t, beat, bar, chord, wave="sine", vol=0.03, gain=0.9)
            # brushed percussion
            for pos in (0.5, 1.5, 2.5, 3.5):
                hat(t, beat, bar * 4 + pos, seed=bar * 7 + int(pos * 2), vol=0.018)
            if bar % 2 == 1:
                snare(t, beat, bar * 4 + 3.0, seed=bar * 5, vol=0.035)
            if bar in (0, 4):
                kick(t, beat, bar * 4, vol=0.14)

        notes = [
            (0, 0.0, 1.0, "A4"), (0, 1.0, 1.0, "C5"), (0, 2.0, 1.5, "F5"), (0, 3.5, 0.5, "E5"),
            (1, 0.0, 1.0, "D5"), (1, 1.0, 0.5, "F5"), (1, 1.5, 0.5, "A5"), (1, 2.0, 1.5, "F5"), (1, 3.5, 0.5, "E5"),
            (2, 0.0, 1.0, "D5"), (2, 1.0, 1.0, "F5"), (2, 2.0, 1.0, "Bb5"), (2, 3.0, 0.5, "A5"), (2, 3.5, 0.5, "G5"),
            (3, 0.0, 1.5, "G5"), (3, 1.5, 0.5, "E5"), (3, 2.0, 1.0, "C5"), (3, 3.0, 1.0, "E5"),
            (4, 0.0, 1.0, "F5"), (4, 1.0, 0.5, "A5"), (4, 1.5, 0.5, "G5"), (4, 2.0, 1.5, "F5"), (4, 3.5, 0.5, "C5"),
            (5, 0.0, 1.0, "E5"), (5, 1.0, 0.5, "A5"), (5, 1.5, 0.5, "C6"), (5, 2.0, 1.0, "A5"), (5, 3.0, 1.0, "E5"),
            (6, 0.0, 1.0, "F5"), (6, 1.0, 1.0, "D5"), (6, 2.0, 1.0, "Bb4"), (6, 3.0, 0.5, "D5"), (6, 3.5, 0.5, "F5"),
            (7, 0.0, 1.5, "G5"), (7, 1.5, 0.5, "E5"), (7, 2.0, 2.0, "C5"),
        ]
        melody(t, beat, notes, wave="tri", duty=0.5, vol=0.18, decay=1.8, gain=1.0, octave_tri=0.0)
        melody(t, beat, notes, wave="sine", duty=0.5, vol=0.045, decay=2.4, gain=1.0, octave_tri=0.0, vibrato=0.003, vib_hz=4.5)

    return build_music(bpm, bars, compose, drive=0.85)


def music_lab():
    bpm, bars = 100.0, 8
    prog = [
        ("A2", ("A3", "C4", "E4")), ("F2", ("A3", "C4", "F4")),
        ("D2", ("D4", "F4", "A4")), ("E2", ("B3", "E4", "G#4")),
        ("A2", ("A3", "C4", "E4")), ("F2", ("A3", "C4", "F4")),
        ("Bb1", ("Bb3", "D4", "F4")), ("E2", ("B3", "E4", "G#4")),
    ]

    def compose(t, beat, _bars):
        for bar, (root, chord) in enumerate(prog):
            # pulsing eighth-note bass
            bass_line(t, beat, bar, root, [
                (i * 0.5, 0 if i % 2 == 0 else 12, 0.4) for i in range(8)
            ], wave="tri", vol=0.28, decay=7.0, gain=0.9)
            # 16th-note arpeggio
            arp(t, beat, bar, chord + (chord[2], chord[1]), step=0.25, wave="square",
                duty=0.125, vol=0.035, decay=12.0, gain=0.9)
            pad(t, beat, bar, chord, wave="saw", vol=0.025, gain=0.8)
            # ticking percussion
            for i in range(8):
                hat(t, beat, bar * 4 + i * 0.5, seed=bar * 31 + i, vol=0.022)
            for pos in (0.0, 2.5):
                kick(t, beat, bar * 4 + pos, vol=0.18)
            if bar % 2 == 1:
                snare(t, beat, bar * 4 + 2.0, seed=bar * 3, vol=0.06)

        notes = [
            (0, 0.0, 1.5, "A4"), (0, 1.5, 0.5, "C5"), (0, 2.0, 1.0, "E5"), (0, 3.0, 1.0, "D5"),
            (1, 0.0, 1.5, "C5"), (1, 1.5, 0.5, "A4"), (1, 2.0, 1.0, "F4"), (1, 3.0, 1.0, "A4"),
            (2, 0.0, 1.0, "D5"), (2, 1.0, 0.5, "F5"), (2, 1.5, 0.5, "E5"), (2, 2.0, 1.5, "D5"), (2, 3.5, 0.5, "A4"),
            (3, 0.0, 1.0, "E5"), (3, 1.0, 1.0, "G#5"), (3, 2.0, 1.0, "B4"), (3, 3.0, 1.0, "E5"),
            (4, 0.0, 1.5, "A5"), (4, 1.5, 0.5, "G5"), (4, 2.0, 1.0, "E5"), (4, 3.0, 1.0, "C5"),
            (5, 0.0, 1.0, "F5"), (5, 1.0, 0.5, "E5"), (5, 1.5, 0.5, "C5"), (5, 2.0, 1.5, "A4"), (5, 3.5, 0.5, "C5"),
            (6, 0.0, 1.0, "D5"), (6, 1.0, 1.0, "F5"), (6, 2.0, 1.0, "Bb5"), (6, 3.0, 0.5, "A5"), (6, 3.5, 0.5, "F5"),
            (7, 0.0, 1.5, "E5"), (7, 1.5, 0.5, "D5"), (7, 2.0, 1.0, "B4"), (7, 3.0, 1.0, "G#4"),
        ]
        melody(t, beat, notes, wave="square", duty=0.125, vol=0.1, decay=2.8, gain=1.0, vibrato=0.006, vib_hz=6.0)

    return build_music(bpm, bars, compose, drive=0.88)


def music_vesper():
    bpm, bars = 124.0, 8
    prog = [
        ("D3", ("D4", "F4", "A4")), ("C3", ("C4", "E4", "G4")),
        ("Bb2", ("D4", "F4", "Bb4")), ("A2", ("C#4", "E4", "A4")),
        ("D3", ("D4", "F4", "A4")), ("C3", ("C4", "E4", "G4")),
        ("Bb2", ("D4", "F4", "Bb4")), ("C3", ("C4", "E4", "G4")),
    ]

    def compose(t, beat, _bars):
        for bar, (root, chord) in enumerate(prog):
            # driving eighth-note bass with octave accents
            bass_line(t, beat, bar, root, [
                (0.0, 0, 0.4), (0.5, 0, 0.4), (1.0, 0, 0.4), (1.5, 12, 0.3),
                (2.0, 0, 0.4), (2.5, 0, 0.4), (3.0, 7, 0.4), (3.5, 12, 0.3),
            ], wave="tri", vol=0.3, decay=6.5, gain=0.92)
            stab(t, beat, bar, (0.5, 1.5, 2.5, 3.5), chord, dur=0.15, wave="square",
                 duty=0.25, vol=0.045, decay=12.0, gain=0.9)
            pad(t, beat, bar, chord, wave="saw", vol=0.028, gain=0.85)
            arp(t, beat, bar, chord + (chord[0],), step=0.25, wave="tri", vol=0.035,
                decay=10.0, gain=0.85)
            # four-on-the-floor kick
            for pos in (0.0, 1.0, 2.0, 3.0):
                kick(t, beat, bar * 4 + pos, vol=0.22)
            for pos in (1.0, 3.0):
                snare(t, beat, bar * 4 + pos, seed=bar * 19 + int(pos), vol=0.085)
            for i in range(8):
                hat(t, beat, bar * 4 + i * 0.5, seed=bar * 23 + i, vol=0.036)

        notes = [
            (0, 0.0, 0.5, "D5"), (0, 0.5, 0.5, "F5"), (0, 1.0, 1.0, "A5"), (0, 2.0, 0.5, "G5"), (0, 2.5, 0.5, "F5"), (0, 3.0, 1.0, "E5"),
            (1, 0.0, 0.5, "E5"), (1, 0.5, 0.5, "G5"), (1, 1.0, 1.0, "C6"), (1, 2.0, 1.0, "B5"), (1, 3.0, 1.0, "G5"),
            (2, 0.0, 0.5, "F5"), (2, 0.5, 0.5, "D5"), (2, 1.0, 1.0, "Bb4"), (2, 2.0, 1.0, "D5"), (2, 3.0, 1.0, "F5"),
            (3, 0.0, 1.0, "E5"), (3, 1.0, 1.0, "A5"), (3, 2.0, 1.5, "C#6"), (3, 3.5, 0.5, "A5"),
            (4, 0.0, 0.5, "D6"), (4, 0.5, 0.5, "A5"), (4, 1.0, 1.0, "F5"), (4, 2.0, 0.5, "G5"), (4, 2.5, 0.5, "A5"), (4, 3.0, 1.0, "D5"),
            (5, 0.0, 0.5, "E5"), (5, 0.5, 0.5, "G5"), (5, 1.0, 1.0, "C6"), (5, 2.0, 0.5, "B5"), (5, 2.5, 0.5, "G5"), (5, 3.0, 1.0, "E5"),
            (6, 0.0, 1.0, "F5"), (6, 1.0, 0.5, "Bb5"), (6, 1.5, 0.5, "A5"), (6, 2.0, 1.0, "F5"), (6, 3.0, 1.0, "D5"),
            (7, 0.0, 1.0, "G5"), (7, 1.0, 1.0, "E5"), (7, 2.0, 1.0, "C5"), (7, 3.0, 1.0, "E5"),
        ]
        melody(t, beat, notes, wave="square", duty=0.25, vol=0.105, decay=3.2, gain=1.0, vibrato=0.004, vib_hz=6.0)
        melody(t, beat, notes, wave="saw", duty=0.5, vol=0.035, decay=4.0, gain=1.0, octave_tri=0.0, vibrato=0.004, vib_hz=6.0)

    return build_music(bpm, bars, compose, drive=0.9)


def music_boss_guardian():
    bpm, bars = 148.0, 8
    prog = [
        ("A2", ("A3", "C4", "E4")), ("A2", ("A3", "C4", "E4")),
        ("F2", ("A3", "C4", "F4")), ("G2", ("B3", "D4", "G4")),
        ("A2", ("A3", "C4", "E4")), ("A2", ("A3", "C4", "E4")),
        ("D2", ("D4", "F4", "A4")), ("E2", ("B3", "E4", "G#4")),
    ]

    def compose(t, beat, _bars):
        for bar, (root, chord) in enumerate(prog):
            bass_line(t, beat, bar, root, [
                (i * 0.5, 0 if i % 2 == 0 else 12, 0.36) for i in range(8)
            ], wave="tri", vol=0.3, decay=7.0, gain=0.92)
            # urgent sixteenth arpeggio
            arp(t, beat, bar, chord + (chord[2], chord[1], chord[2]), step=0.25,
                wave="square", duty=0.125, vol=0.035, decay=12.0, gain=0.9)
            pad(t, beat, bar, chord, wave="saw", vol=0.03, gain=0.85)
            for pos in (0.0, 1.0, 2.0, 3.0):
                kick(t, beat, bar * 4 + pos, vol=0.23)
            for pos in (1.0, 3.0):
                snare(t, beat, bar * 4 + pos, seed=bar * 29 + int(pos), vol=0.1)
            for i in range(8):
                hat(t, beat, bar * 4 + i * 0.5, seed=bar * 37 + i, vol=0.038)

        notes = [
            (0, 0.0, 0.5, "A5"), (0, 0.5, 0.5, "A5"), (0, 1.0, 0.5, "C6"), (0, 1.5, 0.5, "B5"), (0, 2.0, 0.5, "A5"), (0, 2.5, 0.5, "E5"), (0, 3.0, 1.0, "A5"),
            (1, 0.0, 0.5, "G5"), (1, 0.5, 0.5, "A5"), (1, 1.0, 0.5, "C6"), (1, 1.5, 0.5, "D6"), (1, 2.0, 1.0, "E6"), (1, 3.0, 0.5, "C6"), (1, 3.5, 0.5, "A5"),
            (2, 0.0, 1.0, "F5"), (2, 1.0, 0.5, "A5"), (2, 1.5, 0.5, "C6"), (2, 2.0, 1.0, "A5"), (2, 3.0, 0.5, "F5"), (2, 3.5, 0.5, "G5"),
            (3, 0.0, 1.0, "G5"), (3, 1.0, 0.5, "B5"), (3, 1.5, 0.5, "D6"), (3, 2.0, 1.0, "B5"), (3, 3.0, 0.5, "G5"), (3, 3.5, 0.5, "A5"),
            (4, 0.0, 0.5, "A5"), (4, 0.5, 0.5, "E5"), (4, 1.0, 0.5, "A5"), (4, 1.5, 0.5, "C6"), (4, 2.0, 0.5, "E6"), (4, 2.5, 0.5, "D6"), (4, 3.0, 1.0, "C6"),
            (5, 0.0, 0.5, "B5"), (5, 0.5, 0.5, "C6"), (5, 1.0, 1.0, "A5"), (5, 2.0, 0.5, "E5"), (5, 2.5, 0.5, "G5"), (5, 3.0, 1.0, "A5"),
            (6, 0.0, 1.0, "D6"), (6, 1.0, 0.5, "C6"), (6, 1.5, 0.5, "A5"), (6, 2.0, 1.0, "F5"), (6, 3.0, 0.5, "A5"), (6, 3.5, 0.5, "D6"),
            (7, 0.0, 1.0, "E6"), (7, 1.0, 0.5, "D6"), (7, 1.5, 0.5, "B5"), (7, 2.0, 1.0, "G#5"), (7, 3.0, 1.0, "B5"),
        ]
        melody(t, beat, notes, wave="square", duty=0.25, vol=0.12, decay=3.4, gain=1.0, vibrato=0.005, vib_hz=7.0)

    return build_music(bpm, bars, compose, drive=0.92)


def music_boss_chronos():
    bpm, bars = 160.0, 8
    prog = [
        ("E2", ("E3", "G3", "B3")), ("C2", ("C4", "E4", "G4")),
        ("D2", ("D4", "F#4", "A4")), ("B1", ("B3", "D#4", "F#4")),
        ("E2", ("E3", "G3", "B3")), ("C2", ("C4", "E4", "G4")),
        ("A1", ("A3", "C4", "E4")), ("B1", ("B3", "D#4", "F#4")),
    ]

    def compose(t, beat, _bars):
        for bar, (root, chord) in enumerate(prog):
            bass_line(t, beat, bar, root, [
                (i * 0.5, 0 if i % 2 == 0 else 12, 0.34) for i in range(8)
            ], wave="saw", vol=0.2, decay=8.0, gain=0.9)
            bass_line(t, beat, bar, root, [
                (i * 0.5, 0 if i % 2 == 0 else 12, 0.34) for i in range(8)
            ], wave="tri", vol=0.24, decay=7.0, gain=0.9)
            arp(t, beat, bar, chord + (chord[2], chord[1]), step=0.25, wave="square",
                duty=0.125, vol=0.032, decay=13.0, gain=0.9)
            arp(t, beat, bar, chord, step=0.25, wave="saw", vol=0.018, decay=14.0, gain=0.85)
            pad(t, beat, bar, chord, wave="saw", vol=0.03, gain=0.85)
            # syncopated mechanical kick + backbeat snare
            for pos in (0.0, 1.5, 2.0, 3.5):
                kick(t, beat, bar * 4 + pos, vol=0.22)
            for pos in (1.0, 3.0):
                snare(t, beat, bar * 4 + pos, seed=bar * 41 + int(pos), vol=0.1)
            for i in range(16):
                hat(t, beat, bar * 4 + i * 0.25, seed=bar * 43 + i, vol=0.024 if i % 2 else 0.036)

        notes = [
            (0, 0.0, 0.5, "E5"), (0, 0.5, 0.5, "G5"), (0, 1.0, 1.0, "B5"), (0, 2.0, 0.5, "A5"), (0, 2.5, 0.5, "G5"), (0, 3.0, 1.0, "E5"),
            (1, 0.0, 0.5, "G5"), (1, 0.5, 0.5, "C6"), (1, 1.0, 1.0, "E6"), (1, 2.0, 1.0, "D6"), (1, 3.0, 1.0, "C6"),
            (2, 0.0, 0.5, "D5"), (2, 0.5, 0.5, "F#5"), (2, 1.0, 1.0, "A5"), (2, 2.0, 0.5, "D6"), (2, 2.5, 0.5, "C6"), (2, 3.0, 1.0, "A5"),
            (3, 0.0, 1.0, "B5"), (3, 1.0, 0.5, "A5"), (3, 1.5, 0.5, "F#5"), (3, 2.0, 1.0, "D#5"), (3, 3.0, 1.0, "B4"),
            (4, 0.0, 0.5, "E6"), (4, 0.5, 0.5, "B5"), (4, 1.0, 1.0, "G5"), (4, 2.0, 0.5, "A5"), (4, 2.5, 0.5, "B5"), (4, 3.0, 1.0, "E5"),
            (5, 0.0, 0.5, "E6"), (5, 0.5, 0.5, "D6"), (5, 1.0, 1.0, "C6"), (5, 2.0, 1.0, "G5"), (5, 3.0, 0.5, "A5"), (5, 3.5, 0.5, "B5"),
            (6, 0.0, 1.0, "C6"), (6, 1.0, 0.5, "B5"), (6, 1.5, 0.5, "A5"), (6, 2.0, 1.0, "E5"), (6, 3.0, 0.5, "A5"), (6, 3.5, 0.5, "C6"),
            (7, 0.0, 1.0, "B5"), (7, 1.0, 0.5, "A5"), (7, 1.5, 0.5, "F#5"), (7, 2.0, 1.0, "D#5"), (7, 3.0, 1.0, "F#5"),
        ]
        melody(t, beat, notes, wave="square", duty=0.25, vol=0.115, decay=3.4, gain=1.0, vibrato=0.005, vib_hz=8.0)
        melody(t, beat, notes, wave="saw", duty=0.5, vol=0.04, decay=4.2, gain=1.0, octave_tri=0.0, vibrato=0.005, vib_hz=8.0)

    return build_music(bpm, bars, compose, drive=0.92)


def music_wilds():
    bpm, bars = 100.0, 8
    prog = [
        ("E3", ("E4", "G4", "B4")), ("C3", ("C4", "E4", "G4")),
        ("G2", ("B3", "D4", "G4")), ("D3", ("D4", "F#4", "A4")),
        ("E3", ("E4", "G4", "B4")), ("C3", ("C4", "E4", "G4")),
        ("A2", ("A3", "C4", "E4")), ("B2", ("B3", "D#4", "F#4")),
    ]

    def compose(t, beat, _bars):
        for bar, (root, chord) in enumerate(prog):
            bass_line(t, beat, bar, root, [
                (0.0, 0, 0.45), (1.5, 0, 0.3), (2.0, 7, 0.4),
                (3.0, 0, 0.4), (3.5, 12, 0.25),
            ], wave="tri", vol=0.3, decay=5.5, gain=0.9)
            stab(t, beat, bar, (0.5, 1.5, 2.5, 3.5), chord, dur=0.15, wave="square",
                 duty=0.125, vol=0.042, decay=13.0, gain=0.88)
            arp(t, beat, bar, chord, step=0.5, wave="tri", vol=0.042, decay=6.0, gain=0.85)
            for pos in (0.0, 2.0):
                kick(t, beat, bar * 4 + pos, vol=0.19)
            for pos in (1.0, 3.0):
                snare(t, beat, bar * 4 + pos, seed=bar * 13 + int(pos), vol=0.07)
            for pos in (0.5, 1.5, 2.5, 3.5):
                hat(t, beat, bar * 4 + pos, seed=bar * 19 + int(pos * 2), vol=0.034)

        notes = [
            (0, 0.0, 0.5, "E5"), (0, 0.5, 0.5, "G5"), (0, 1.0, 0.5, "B5"), (0, 1.5, 0.5, "A5"), (0, 2.0, 1.0, "G5"), (0, 3.0, 0.5, "E5"), (0, 3.5, 0.5, "D5"),
            (1, 0.0, 0.5, "E5"), (1, 0.5, 0.5, "G5"), (1, 1.0, 0.5, "C6"), (1, 1.5, 0.5, "B5"), (1, 2.0, 1.0, "G5"), (1, 3.0, 1.0, "E5"),
            (2, 0.0, 0.5, "D5"), (2, 0.5, 0.5, "G5"), (2, 1.0, 0.5, "B5"), (2, 1.5, 0.5, "A5"), (2, 2.0, 1.0, "G5"), (2, 3.0, 0.5, "D5"), (2, 3.5, 0.5, "B4"),
            (3, 0.0, 0.5, "A4"), (3, 0.5, 0.5, "D5"), (3, 1.0, 0.5, "F#5"), (3, 1.5, 0.5, "A5"), (3, 2.0, 1.0, "F#5"), (3, 3.0, 1.0, "D5"),
            (4, 0.0, 0.5, "E5"), (4, 0.5, 0.5, "G5"), (4, 1.0, 0.5, "B5"), (4, 1.5, 0.5, "D6"), (4, 2.0, 1.0, "B5"), (4, 3.0, 0.5, "A5"), (4, 3.5, 0.5, "G5"),
            (5, 0.0, 0.5, "E5"), (5, 0.5, 0.5, "G5"), (5, 1.0, 0.5, "C6"), (5, 1.5, 0.5, "E6"), (5, 2.0, 1.0, "C6"), (5, 3.0, 1.0, "G5"),
            (6, 0.0, 0.5, "A5"), (6, 0.5, 0.5, "C6"), (6, 1.0, 0.5, "E6"), (6, 1.5, 0.5, "C6"), (6, 2.0, 1.0, "A5"), (6, 3.0, 0.5, "G5"), (6, 3.5, 0.5, "E5"),
            (7, 0.0, 0.5, "F#5"), (7, 0.5, 0.5, "A5"), (7, 1.0, 0.5, "B5"), (7, 1.5, 0.5, "D#6"), (7, 2.0, 1.0, "B5"), (7, 3.0, 1.0, "F#5"),
        ]
        melody(t, beat, notes, wave="square", duty=0.25, vol=0.105, decay=3.0, gain=1.0)
        melody(t, beat, notes, wave="tri", duty=0.5, vol=0.09, decay=2.4, gain=1.0, octave_tri=0.0)

    return build_music(bpm, bars, compose, drive=0.9)


def music_quarry():
    bpm, bars = 92.0, 8
    prog = [
        ("D3", ("D4", "F4", "A4")), ("Bb2", ("Bb3", "D4", "F4")),
        ("G2", ("G3", "Bb3", "D4")), ("A2", ("A3", "C#4", "E4")),
        ("D3", ("D4", "F4", "A4")), ("F2", ("F3", "A3", "C4")),
        ("C3", ("C4", "E4", "G4")), ("A2", ("A3", "C#4", "E4")),
    ]

    def compose(t, beat, _bars):
        for bar, (root, chord) in enumerate(prog):
            bass_line(t, beat, bar, root, [
                (0.0, 0, 1.2), (2.0, 0, 0.7), (2.75, 7, 0.4), (3.5, 12, 0.35),
            ], wave="tri", vol=0.3, decay=5.0, gain=0.9)
            pad(t, beat, bar, chord, wave="saw", vol=0.022, gain=0.75)
            arp(t, beat, bar, (chord[0], chord[1], chord[2], chord[1], chord[0], chord[2]),
                step=0.25, wave="tri", vol=0.04, decay=9.0, gain=0.82)
            for pos in (0.0, 2.0):
                kick(t, beat, bar * 4 + pos, vol=0.16)
            for pos in (1.0, 3.0):
                snare(t, beat, bar * 4 + pos, seed=bar * 23 + int(pos), vol=0.055)
            for i in range(4):
                hat(t, beat, bar * 4 + i + 0.5, seed=bar * 29 + i, vol=0.022)

        notes = [
            (0, 0.0, 1.0, "D5"), (0, 1.0, 0.5, "F5"), (0, 1.5, 0.5, "A5"), (0, 2.0, 1.5, "G5"), (0, 3.5, 0.5, "F5"),
            (1, 0.0, 1.0, "D5"), (1, 1.0, 0.5, "F5"), (1, 1.5, 0.5, "Bb5"), (1, 2.0, 1.0, "A5"), (1, 3.0, 1.0, "F5"),
            (2, 0.0, 1.0, "G5"), (2, 1.0, 0.5, "Bb5"), (2, 1.5, 0.5, "A5"), (2, 2.0, 1.5, "G5"), (2, 3.5, 0.5, "D5"),
            (3, 0.0, 1.0, "E5"), (3, 1.0, 0.5, "C#5"), (3, 1.5, 0.5, "E5"), (3, 2.0, 1.0, "A5"), (3, 3.0, 1.0, "E5"),
            (4, 0.0, 0.5, "A5"), (4, 0.5, 0.5, "D6"), (4, 1.0, 1.0, "C6"), (4, 2.0, 1.0, "A5"), (4, 3.0, 0.5, "G5"), (4, 3.5, 0.5, "F5"),
            (5, 0.0, 1.0, "A5"), (5, 1.0, 0.5, "G5"), (5, 1.5, 0.5, "F5"), (5, 2.0, 1.5, "C5"), (5, 3.5, 0.5, "F5"),
            (6, 0.0, 1.0, "G5"), (6, 1.0, 0.5, "E5"), (6, 1.5, 0.5, "G5"), (6, 2.0, 1.0, "C6"), (6, 3.0, 0.5, "B5"), (6, 3.5, 0.5, "G5"),
            (7, 0.0, 1.5, "A5"), (7, 1.5, 0.5, "G5"), (7, 2.0, 1.0, "E5"), (7, 3.0, 1.0, "C#5"),
        ]
        melody(t, beat, notes, wave="square", duty=0.125, vol=0.085, decay=3.4, gain=0.95, octave_tri=0.03, vibrato=0.005, vib_hz=5.0)
        # Crystalline bell echoes (high sine answers)
        bells = [
            (0, 2.5, 0.5, "A5"), (1, 2.5, 0.5, "D6"), (2, 0.5, 0.5, "Bb5"),
            (3, 2.5, 0.5, "E6"), (4, 3.0, 0.5, "D6"), (5, 0.0, 0.5, "C6"),
            (6, 2.5, 0.5, "E6"), (7, 0.0, 0.5, "A5"),
        ]
        melody(t, beat, bells, wave="sine", duty=0.5, vol=0.06, decay=6.0, gain=1.0, octave_tri=0.0, vibrato=0.003, vib_hz=4.5)

    return build_music(bpm, bars, compose, drive=0.88)


def music_victory():
    bpm, bars = 100.0, 4
    prog = [
        ("C3", ("C4", "E4", "G4")), ("F2", ("A3", "C4", "F4")),
        ("G2", ("B3", "D4", "G4")), ("C3", ("C4", "E4", "G4")),
    ]

    def compose(t, beat, _bars):
        for bar, (root, chord) in enumerate(prog):
            bass_line(t, beat, bar, root, [
                (0.0, 0, 0.8), (1.0, 0, 0.8), (2.0, 0, 0.8), (3.0, 0, 0.8),
                (2.0, 7, 0.5), (3.0, 12, 0.5),
            ], wave="tri", vol=0.3, decay=4.5, gain=0.9)
            arp(t, beat, bar, chord + (chord[2],), step=0.25, wave="tri", vol=0.05,
                decay=8.0, gain=0.85)
            pad(t, beat, bar, chord, wave="saw", vol=0.025, gain=0.8)
            for pos in (0.0, 2.0):
                kick(t, beat, bar * 4 + pos, vol=0.2)
            for pos in (1.0, 3.0):
                snare(t, beat, bar * 4 + pos, seed=bar * 53 + int(pos), vol=0.07)
            for i in range(8):
                hat(t, beat, bar * 4 + i * 0.5, seed=bar * 59 + i, vol=0.032)

        notes = [
            (0, 0.0, 0.5, "C5"), (0, 0.5, 0.5, "E5"), (0, 1.0, 0.5, "G5"), (0, 1.5, 0.5, "C6"), (0, 2.0, 1.0, "G5"), (0, 3.0, 0.5, "A5"), (0, 3.5, 0.5, "B5"),
            (1, 0.0, 1.0, "C6"), (1, 1.0, 1.0, "A5"), (1, 2.0, 0.5, "F5"), (1, 2.5, 0.5, "A5"), (1, 3.0, 1.0, "C6"),
            (2, 0.0, 0.5, "B5"), (2, 0.5, 0.5, "D6"), (2, 1.0, 1.0, "G5"), (2, 2.0, 0.5, "A5"), (2, 2.5, 0.5, "B5"), (2, 3.0, 1.0, "D6"),
            (3, 0.0, 2.0, "C6"), (3, 2.0, 1.0, "G5"), (3, 3.0, 1.0, "E5"),
        ]
        melody(t, beat, notes, wave="square", duty=0.25, vol=0.125, decay=2.8, gain=1.0, vibrato=0.004, vib_hz=6.0)
        melody(t, beat, notes, wave="tri", duty=0.5, vol=0.13, decay=2.2, gain=1.0, octave_tri=0.0, vibrato=0.004, vib_hz=6.0)

    return build_music(bpm, bars, compose, drive=0.9)


# --------------------------------------------------------------------------- sfx
def sfx_ui_move():
    t = Track(0.08)
    t.add(0.0, tone(660, 0.06, "square", duty=0.25, vol=0.16, decay=20.0, freq_end=880))
    return t.finish()


def sfx_ui_confirm():
    t = Track(0.24)
    t.add(0.0, tone(660, 0.08, "square", duty=0.25, vol=0.18, decay=12.0))
    t.add(0.06, tone(990, 0.16, "square", duty=0.25, vol=0.18, decay=9.0))
    t.add(0.06, tone(495, 0.16, "tri", vol=0.16, decay=9.0))
    return t.finish()


def sfx_ui_cancel():
    t = Track(0.2)
    t.add(0.0, tone(440, 0.18, "square", duty=0.25, vol=0.17, decay=9.0, freq_end=220))
    t.add(0.0, tone(220, 0.18, "tri", vol=0.14, decay=10.0, freq_end=110))
    return t.finish()


def sfx_ui_open():
    t = Track(0.2)
    t.add(0.0, tone(330, 0.16, "tri", vol=0.18, decay=6.0, freq_end=660))
    t.add(0.0, tone(660, 0.12, "square", duty=0.125, vol=0.07, decay=10.0, freq_end=1320))
    return t.finish()


def sfx_ui_close():
    t = Track(0.18)
    t.add(0.0, tone(660, 0.15, "tri", vol=0.18, decay=7.0, freq_end=300))
    t.add(0.0, tone(330, 0.12, "square", duty=0.125, vol=0.06, decay=11.0, freq_end=150))
    return t.finish()


def sfx_dialogue_blip():
    t = Track(0.06)
    t.add(0.0, tone(540, 0.05, "square", duty=0.25, vol=0.12, decay=30.0))
    t.add(0.0, tone(270, 0.05, "tri", vol=0.08, decay=30.0))
    return t.finish()


def sfx_message():
    t = Track(0.3)
    t.add(0.0, tone(660, 0.12, "tri", vol=0.18, decay=10.0))
    t.add(0.08, tone(880, 0.2, "tri", vol=0.18, decay=9.0))
    t.add(0.08, tone(440, 0.2, "sine", vol=0.1, decay=9.0))
    return t.finish()


def sfx_quest_update():
    t = Track(0.55)
    for i, f in enumerate((523.25, 659.25, 783.99, 1046.5)):
        t.add(i * 0.085, tone(f, 0.3, "tri", vol=0.2, decay=8.0))
        t.add(i * 0.085, tone(f * 2, 0.2, "square", duty=0.125, vol=0.05, decay=12.0))
    return t.finish()


def sfx_journal_open():
    t = Track(0.32)
    t.add(0.0, noise(0.16, vol=0.18, decay=18.0, seed=21, lp=0.18))
    t.add(0.03, tone(440, 0.16, "tri", vol=0.15, decay=8.0, freq_end=620))
    t.add(0.14, tone(880, 0.16, "tri", vol=0.1, decay=12.0))
    return t.finish()


def sfx_door_open():
    t = Track(0.38)
    t.add(0.0, noise(0.22, vol=0.22, decay=12.0, seed=31, lp=0.12))
    t.add(0.02, tone(120, 0.3, "tri", vol=0.22, decay=10.0, freq_end=190))
    t.add(0.2, tone(660, 0.14, "tri", vol=0.1, decay=14.0))
    return t.finish()


def sfx_door_close():
    t = Track(0.26)
    t.add(0.0, tone(140, 0.18, "tri", vol=0.26, decay=20.0, freq_end=60))
    t.add(0.0, noise(0.12, vol=0.2, decay=30.0, seed=33, lp=0.25))
    t.add(0.08, tone(80, 0.14, "tri", vol=0.2, decay=26.0, freq_end=45))
    return t.finish()


def sfx_chest_open():
    t = Track(0.55)
    t.add(0.0, tone(180, 0.22, "tri", vol=0.2, decay=10.0, freq_end=340))
    t.add(0.0, noise(0.16, vol=0.1, decay=18.0, seed=37, lp=0.3))
    for i, f in enumerate((783.99, 1046.5, 1318.5, 1568.0)):
        t.add(0.16 + i * 0.07, tone(f, 0.26, "square", duty=0.25, vol=0.12, decay=10.0))
        t.add(0.16 + i * 0.07, tone(f / 2, 0.26, "tri", vol=0.1, decay=10.0))
    return t.finish()


def sfx_craft():
    t = Track(0.5)
    for i, st in enumerate((0.0, 0.14)):
        t.add(st, noise(0.05, vol=0.3, decay=50.0, seed=41 + i, lp=0.6))
        t.add(st, tone(920 + i * 140, 0.14, "square", duty=0.25, vol=0.13, decay=16.0))
        t.add(st, tone(460, 0.12, "tri", vol=0.16, decay=18.0))
    t.add(0.3, tone(1318.5, 0.18, "tri", vol=0.12, decay=12.0))
    return t.finish()


def sfx_recycle():
    t = Track(0.45)
    t.add(0.0, tone(240, 0.4, "saw", vol=0.14, decay=5.0, freq_end=130, vibrato=0.05, vib_hz=32.0))
    t.add(0.0, noise(0.3, vol=0.16, decay=10.0, seed=43, lp=0.35))
    t.add(0.22, tone(660, 0.12, "square", duty=0.125, vol=0.1, decay=14.0, freq_end=440))
    return t.finish()


def sfx_purchase():
    t = Track(0.36)
    t.add(0.0, tone(1318.5, 0.08, "square", duty=0.25, vol=0.14, decay=14.0))
    t.add(0.07, tone(1760.0, 0.2, "square", duty=0.25, vol=0.14, decay=10.0))
    t.add(0.07, tone(880.0, 0.2, "tri", vol=0.13, decay=10.0))
    t.add(0.0, noise(0.04, vol=0.1, decay=50.0, seed=47, lp=0.8))
    return t.finish()


def sfx_sleep():
    t = Track(0.85)
    t.add(0.0, tone(440, 0.4, "tri", vol=0.18, decay=3.5, freq_end=330))
    t.add(0.28, tone(330, 0.5, "tri", vol=0.16, decay=3.0, freq_end=220))
    t.add(0.1, noise(0.6, vol=0.05, decay=3.0, seed=51, lp=0.1))
    return t.finish()


def sfx_save():
    t = Track(0.5)
    for i, f in enumerate((523.25, 659.25, 783.99, 1046.5)):
        t.add(i * 0.08, tone(f, 0.26, "tri", vol=0.17, decay=9.0))
    t.add(0.24, tone(1046.5, 0.24, "square", duty=0.125, vol=0.05, decay=12.0))
    return t.finish()


def sfx_load():
    t = Track(0.5)
    for i, f in enumerate((1046.5, 783.99, 659.25, 523.25)):
        t.add(i * 0.08, tone(f, 0.26, "tri", vol=0.17, decay=9.0))
    t.add(0.24, tone(523.25, 0.24, "square", duty=0.125, vol=0.05, decay=12.0))
    return t.finish()


def sfx_terminal():
    t = Track(0.65)
    for i, f in enumerate((440.0, 659.25, 880.0)):
        t.add(i * 0.12, tone(f, 0.1, "square", duty=0.25, vol=0.16, decay=12.0))
        t.add(i * 0.12, tone(f * 2, 0.1, "tri", vol=0.08, decay=14.0))
    t.add(0.36, tone(880.0, 0.28, "tri", vol=0.16, decay=6.0, vibrato=0.01, vib_hz=14.0))
    t.add(0.36, noise(0.2, vol=0.06, decay=10.0, seed=61, lp=0.6))
    return t.finish()


def sfx_pump_repair():
    t = Track(1.0)
    t.add(0.0, noise(0.8, vol=0.2, decay=4.0, seed=67, lp=0.2))
    t.add(0.0, tone(110, 0.8, "tri", vol=0.22, decay=2.5, freq_end=220))
    t.add(0.0, tone(165, 0.5, "square", duty=0.25, vol=0.06, decay=5.0, freq_end=330))
    t.add(0.55, noise(0.06, vol=0.28, decay=40.0, seed=69, lp=0.5))
    t.add(0.62, tone(880, 0.25, "tri", vol=0.14, decay=8.0))
    t.add(0.7, tone(1100, 0.25, "tri", vol=0.12, decay=8.0))
    return t.finish()


def sfx_device_activate():
    t = Track(0.6)
    t.add(0.0, tone(110, 0.5, "saw", vol=0.16, decay=3.0, freq_end=440))
    t.add(0.0, tone(220, 0.45, "square", duty=0.25, vol=0.08, decay=4.0, freq_end=880))
    t.add(0.34, tone(880, 0.22, "square", duty=0.25, vol=0.14, decay=10.0))
    t.add(0.34, tone(1320, 0.22, "tri", vol=0.12, decay=10.0))
    return t.finish()


def sfx_switch_flip():
    t = Track(0.14)
    t.add(0.0, noise(0.04, vol=0.24, decay=50.0, seed=71, lp=0.7))
    t.add(0.0, tone(880, 0.1, "square", duty=0.25, vol=0.16, decay=20.0, freq_end=440))
    return t.finish()


def sfx_swing():
    t = Track(0.2)
    t.add(0.0, noise(0.16, vol=0.2, decay=16.0, seed=73, lp=0.35))
    t.add(0.0, tone(360, 0.14, "square", duty=0.25, vol=0.12, decay=16.0, freq_end=140))
    return t.finish()


def sfx_hit():
    t = Track(0.18)
    t.add(0.0, noise(0.09, vol=0.3, decay=38.0, seed=79, lp=0.45))
    t.add(0.0, tone(260, 0.14, "square", duty=0.5, vol=0.24, decay=18.0, freq_end=90))
    t.add(0.0, tone(130, 0.12, "tri", vol=0.2, decay=22.0, freq_end=60))
    return t.finish()


def sfx_enemy_die():
    t = Track(0.38)
    t.add(0.0, noise(0.22, vol=0.22, decay=14.0, seed=83, lp=0.4))
    t.add(0.0, tone(420, 0.32, "square", duty=0.25, vol=0.2, decay=8.0, freq_end=80))
    t.add(0.04, tone(640, 0.26, "tri", vol=0.16, decay=10.0, freq_end=180))
    return t.finish()


def sfx_energy_pulse():
    t = Track(0.42)
    t.add(0.0, tone(880, 0.36, "square", duty=0.125, vol=0.13, decay=5.0, freq_end=1320, vibrato=0.03, vib_hz=26.0))
    t.add(0.0, tone(440, 0.38, "tri", vol=0.2, decay=4.0, freq_end=880, vibrato=0.02, vib_hz=22.0))
    t.add(0.0, tone(1320, 0.3, "sine", vol=0.08, decay=7.0, freq_end=1760))
    return t.finish()


def sfx_spark_zap():
    t = Track(0.22)
    t.add(0.0, noise(0.1, vol=0.18, decay=26.0, seed=131, lp=0.15))
    t.add(0.0, tone(1480, 0.1, "square", duty=0.125, vol=0.14, decay=16.0, freq_end=420, vibrato=0.08, vib_hz=55.0))
    t.add(0.04, tone(988, 0.12, "saw", vol=0.1, decay=18.0, freq_end=360))
    t.add(0.09, tone(1760, 0.1, "tri", vol=0.1, decay=20.0, freq_end=660))
    return t.finish()


def sfx_lance_thrust():
    t = Track(0.3)
    t.add(0.0, noise(0.22, vol=0.22, decay=12.0, seed=137, lp=0.6))
    t.add(0.0, tone(520, 0.22, "tri", vol=0.16, decay=10.0, freq_end=1560))
    t.add(0.02, tone(1040, 0.18, "square", duty=0.125, vol=0.07, decay=14.0, freq_end=2080))
    return t.finish()


def sfx_maul_slam():
    t = Track(0.55)
    t.add(0.0, noise(0.34, vol=0.3, decay=10.0, seed=139, lp=0.25))
    t.add(0.0, tone(120, 0.5, "tri", vol=0.32, decay=5.0, freq_end=38))
    t.add(0.0, tone(180, 0.42, "saw", vol=0.16, decay=7.0, freq_end=52))
    t.add(0.03, tone(240, 0.32, "square", duty=0.5, vol=0.1, decay=9.0, freq_end=70))
    t.add(0.06, tone(880, 0.24, "tri", vol=0.05, decay=12.0, freq_end=440))
    return t.finish()


def sfx_boomerang_throw():
    t = Track(0.42)
    t.add(0.0, tone(420, 0.42, "tri", vol=0.16, decay=4.5, freq_end=720, vibrato=0.07, vib_hz=16.0))
    t.add(0.0, noise(0.24, vol=0.12, decay=11.0, seed=149, lp=0.45))
    t.add(0.06, tone(840, 0.32, "sine", vol=0.09, decay=6.0, freq_end=1180, vibrato=0.05, vib_hz=18.0))
    return t.finish()


def sfx_luma_beam():
    t = Track(0.5)
    t.add(0.0, tone(1568, 0.44, "saw", vol=0.1, decay=4.0, freq_end=784, vibrato=0.03, vib_hz=30.0))
    t.add(0.0, tone(784, 0.46, "tri", vol=0.2, decay=3.5, freq_end=392))
    t.add(0.0, tone(2093, 0.34, "sine", vol=0.08, decay=6.0, freq_end=1046.5))
    t.add(0.0, noise(0.14, vol=0.1, decay=20.0, seed=151, lp=0.7))
    return t.finish()


def sfx_luma_tri():
    t = Track(0.3)
    for i, f in enumerate((784.0, 988.0, 1318.5)):
        t.add(i * 0.035, tone(f, 0.2, "square", duty=0.25, vol=0.11, decay=8.0, freq_end=f * 1.35))
        t.add(i * 0.035, tone(f / 2, 0.22, "tri", vol=0.12, decay=7.0))
    return t.finish()


def sfx_pulse_explode():
    t = Track(0.32)
    t.add(0.0, noise(0.2, vol=0.24, decay=18.0, seed=89, lp=0.5))
    t.add(0.0, tone(660, 0.28, "square", duty=0.25, vol=0.16, decay=10.0, freq_end=220))
    t.add(0.0, tone(330, 0.26, "tri", vol=0.18, decay=12.0, freq_end=110))
    return t.finish()


def sfx_shield():
    t = Track(0.55)
    t.add(0.0, tone(330, 0.5, "tri", vol=0.2, decay=4.0, freq_end=440))
    t.add(0.0, tone(495, 0.5, "sine", vol=0.14, decay=4.5, freq_end=660, vibrato=0.02, vib_hz=12.0))
    t.add(0.0, tone(660, 0.4, "square", duty=0.125, vol=0.05, decay=7.0, freq_end=880))
    return t.finish()


def sfx_dodge():
    t = Track(0.16)
    t.add(0.0, noise(0.14, vol=0.24, decay=16.0, seed=97, lp=0.3))
    t.add(0.0, tone(500, 0.12, "tri", vol=0.1, decay=14.0, freq_end=180))
    return t.finish()


def sfx_switch():
    t = Track(0.32)
    t.add(0.0, tone(523.25, 0.12, "tri", vol=0.18, decay=10.0))
    t.add(0.08, tone(783.99, 0.22, "tri", vol=0.2, decay=8.0))
    t.add(0.08, tone(1046.5, 0.2, "square", duty=0.125, vol=0.08, decay=10.0))
    return t.finish()


def sfx_hurt():
    t = Track(0.45)
    t.add(0.0, tone(420, 0.34, "square", duty=0.5, vol=0.28, decay=4.5, freq_end=110, vibrato=0.03, vib_hz=26.0))
    t.add(0.0, tone(210, 0.34, "saw", vol=0.14, decay=5.0, freq_end=55))
    t.add(0.02, noise(0.15, vol=0.16, decay=16.0, seed=101, lp=0.4))
    return t.finish()


def sfx_death():
    t = Track(0.95)
    t.add(0.0, tone(440, 0.9, "square", duty=0.25, vol=0.22, decay=2.2, freq_end=55, vibrato=0.02, vib_hz=12.0))
    t.add(0.0, tone(220, 0.9, "saw", vol=0.12, decay=2.4, freq_end=40))
    t.add(0.1, noise(0.5, vol=0.14, decay=7.0, seed=103, lp=0.3))
    return t.finish()


def sfx_respawn():
    t = Track(0.65)
    for i, f in enumerate((329.63, 440.0, 659.25, 880.0)):
        t.add(i * 0.09, tone(f, 0.34, "tri", vol=0.2, decay=7.0))
        t.add(i * 0.09, tone(f * 2, 0.24, "sine", vol=0.08, decay=10.0))
    return t.finish()


def sfx_heal():
    t = Track(0.55)
    for i, f in enumerate((523.25, 659.25, 783.99, 1046.5)):
        t.add(i * 0.075, tone(f, 0.3, "tri", vol=0.16, decay=8.0))
        t.add(i * 0.075, tone(f * 2, 0.22, "sine", vol=0.07, decay=10.0))
    return t.finish()


def sfx_potion():
    t = Track(0.34)
    t.add(0.0, tone(400, 0.1, "sine", vol=0.2, decay=10.0, freq_end=720))
    t.add(0.11, tone(520, 0.14, "sine", vol=0.2, decay=9.0, freq_end=900))
    t.add(0.0, noise(0.1, vol=0.06, decay=20.0, seed=107, lp=0.6))
    return t.finish()


def sfx_pickup():
    t = Track(0.24)
    t.add(0.0, tone(880, 0.08, "square", duty=0.25, vol=0.16, decay=12.0))
    t.add(0.06, tone(1174.7, 0.18, "square", duty=0.25, vol=0.16, decay=10.0))
    t.add(0.06, tone(587.3, 0.16, "tri", vol=0.14, decay=11.0))
    return t.finish()


def sfx_coin():
    t = Track(0.28)
    t.add(0.0, tone(1318.5, 0.07, "square", duty=0.5, vol=0.14, decay=10.0))
    t.add(0.05, tone(1760.0, 0.22, "square", duty=0.5, vol=0.14, decay=9.0))
    t.add(0.05, tone(880.0, 0.2, "tri", vol=0.14, decay=10.0))
    return t.finish()


def sfx_item_gain():
    t = Track(0.4)
    for i, f in enumerate((659.25, 880.0, 1318.5)):
        t.add(i * 0.07, tone(f, 0.28, "tri", vol=0.18, decay=8.0))
        t.add(i * 0.07, tone(f, 0.2, "square", duty=0.125, vol=0.05, decay=12.0))
    return t.finish()


def sfx_level_up():
    t = Track(1.0)
    notes = (523.25, 659.25, 783.99, 1046.5, 1318.5, 1568.0, 2093.0)
    for i, f in enumerate(notes):
        st = i * 0.075
        t.add(st, tone(f, 0.34, "square", duty=0.25, vol=0.14, decay=7.0))
        t.add(st, tone(f / 2, 0.34, "tri", vol=0.15, decay=6.0))
    st = 7 * 0.075 + 0.02
    for f, v in ((523.25, 0.13), (659.25, 0.11), (783.99, 0.11), (1046.5, 0.13), (1318.5, 0.08)):
        t.add(st, tone(f, 0.6, "tri", vol=v, decay=3.6))
    t.add(st, tone(130.81, 0.6, "tri", vol=0.22, decay=3.4))
    return t.finish()


def sfx_slime_hop():
    t = Track(0.14)
    t.add(0.0, tone(170, 0.12, "tri", vol=0.2, decay=14.0, freq_end=330))
    t.add(0.0, noise(0.05, vol=0.06, decay=40.0, seed=109, lp=0.4))
    return t.finish()


def sfx_boss_roar():
    t = Track(0.9)
    t.add(0.0, tone(120, 0.85, "saw", vol=0.22, decay=1.8, freq_end=48, vibrato=0.06, vib_hz=16.0))
    t.add(0.0, tone(60, 0.85, "square", duty=0.5, vol=0.16, decay=2.0, freq_end=30, vibrato=0.05, vib_hz=11.0))
    t.add(0.0, noise(0.7, vol=0.2, decay=3.5, seed=113, lp=0.15))
    return t.finish()


def sfx_boss_hit():
    t = Track(0.22)
    t.add(0.0, noise(0.12, vol=0.3, decay=26.0, seed=127, lp=0.4))
    t.add(0.0, tone(200, 0.18, "square", duty=0.5, vol=0.24, decay=14.0, freq_end=70))
    t.add(0.0, tone(100, 0.18, "tri", vol=0.2, decay=16.0, freq_end=45))
    return t.finish()


def sfx_boss_defeat():
    t = Track(1.7)
    t.add(0.0, tone(330, 1.2, "saw", vol=0.18, decay=1.6, freq_end=40, vibrato=0.05, vib_hz=14.0))
    t.add(0.0, tone(165, 1.3, "square", duty=0.25, vol=0.14, decay=1.8, freq_end=35))
    t.add(0.0, noise(1.1, vol=0.26, decay=3.2, seed=131, lp=0.22))
    for i, f in enumerate((523.25, 659.25, 783.99, 1046.5, 1318.5)):
        t.add(0.75 + i * 0.1, tone(f, 0.7, "tri", vol=0.16, decay=3.2))
    t.add(1.2, tone(261.63, 0.45, "tri", vol=0.18, decay=4.0))
    return t.finish()


def sfx_gear_volley():
    t = Track(0.5)
    for i in range(4):
        st = i * 0.075
        t.add(st, tone(1400 - i * 110, 0.16, "saw", vol=0.13, decay=11.0, freq_end=520, vibrato=0.04, vib_hz=40.0))
        t.add(st, noise(0.05, vol=0.1, decay=40.0, seed=137 + i, lp=0.75))
    return t.finish()


def sfx_drone_alert():
    t = Track(0.42)
    for i, f in enumerate((880.0, 660.0, 880.0, 660.0)):
        t.add(i * 0.085, tone(f, 0.09, "square", duty=0.25, vol=0.15, decay=12.0))
        t.add(i * 0.085, tone(f / 2, 0.09, "tri", vol=0.1, decay=12.0))
    return t.finish()


def sfx_drone_shot():
    t = Track(0.28)
    t.add(0.0, tone(960, 0.22, "square", duty=0.25, vol=0.16, decay=10.0, freq_end=300))
    t.add(0.0, noise(0.1, vol=0.16, decay=26.0, seed=139, lp=0.55))
    return t.finish()


def sfx_fishing_cast():
    t = Track(0.5)
    t.add(0.0, noise(0.3, vol=0.14, decay=7.0, seed=149, lp=0.25))
    t.add(0.05, tone(700, 0.22, "sine", vol=0.12, decay=8.0, freq_end=1400))
    t.add(0.28, noise(0.16, vol=0.22, decay=16.0, seed=151, lp=0.18))
    t.add(0.28, tone(260, 0.18, "sine", vol=0.18, decay=12.0, freq_end=110))
    return t.finish()


def sfx_fishing_catch():
    t = Track(0.65)
    for i, f in enumerate((523.25, 659.25, 783.99, 1046.5, 1318.5)):
        t.add(i * 0.07, tone(f, 0.3, "square", duty=0.25, vol=0.12, decay=9.0))
        t.add(i * 0.07, tone(f / 2, 0.3, "tri", vol=0.15, decay=8.0))
    t.add(0.0, noise(0.2, vol=0.14, decay=12.0, seed=157, lp=0.2))
    return t.finish()


def sfx_fish_escape():
    t = Track(0.4)
    t.add(0.0, tone(640, 0.32, "tri", vol=0.18, decay=7.0, freq_end=260))
    t.add(0.0, noise(0.24, vol=0.2, decay=12.0, seed=163, lp=0.18))
    t.add(0.14, tone(320, 0.2, "sine", vol=0.14, decay=10.0, freq_end=140))
    return t.finish()


def sfx_train_whistle():
    t = Track(1.15)
    t.add(0.0, tone(440, 0.9, "square", duty=0.5, vol=0.11, decay=1.6, vibrato=0.012, vib_hz=6.0))
    t.add(0.0, tone(554.37, 0.9, "saw", vol=0.1, decay=1.6, vibrato=0.012, vib_hz=6.0))
    t.add(0.0, tone(220, 0.95, "tri", vol=0.16, decay=1.4))
    t.add(0.1, noise(0.7, vol=0.08, decay=3.0, seed=167, lp=0.5))
    return t.finish()


def sfx_chapter_complete():
    t = Track(1.5)
    notes = (523.25, 659.25, 783.99, 1046.5, 1318.5, 1568.0, 2093.0)
    for i, f in enumerate(notes):
        st = i * 0.09
        t.add(st, tone(f, 0.36, "square", duty=0.25, vol=0.14, decay=7.0))
        t.add(st, tone(f / 2, 0.36, "tri", vol=0.15, decay=6.5))
    st = 7 * 0.09 + 0.02
    for f, v in ((523.25, 0.14), (659.25, 0.12), (783.99, 0.12), (1046.5, 0.14), (1318.5, 0.08)):
        t.add(st, tone(f, 0.65, "tri", vol=v, decay=3.2))
    t.add(st, tone(130.81, 0.65, "tri", vol=0.22, decay=3.0))
    return t.finish()


def sfx_frost_pick():
    t = Track(0.5)
    t.add(0.0, noise(0.18, vol=0.22, decay=16.0, seed=181, lp=0.55))
    t.add(0.0, tone(1046.5, 0.14, "square", duty=0.25, vol=0.12, decay=14.0, freq_end=1568.0))
    t.add(0.02, tone(130, 0.34, "tri", vol=0.26, decay=7.0, freq_end=58))
    t.add(0.07, tone(2093, 0.26, "sine", vol=0.09, decay=8.0, freq_end=1568.0))
    t.add(0.1, noise(0.2, vol=0.1, decay=14.0, seed=183, lp=0.7))
    return t.finish()


def sfx_wisp_shot():
    t = Track(0.34)
    t.add(0.0, tone(880, 0.26, "sine", vol=0.16, decay=8.0, freq_end=1320.0, vibrato=0.05, vib_hz=22.0))
    t.add(0.0, tone(440, 0.24, "tri", vol=0.14, decay=10.0, freq_end=660.0))
    t.add(0.0, noise(0.12, vol=0.1, decay=22.0, seed=187, lp=0.75))
    return t.finish()


def sfx_golem_slam():
    t = Track(0.65)
    t.add(0.0, noise(0.4, vol=0.32, decay=8.0, seed=191, lp=0.22))
    t.add(0.0, tone(96, 0.58, "tri", vol=0.32, decay=4.5, freq_end=32))
    t.add(0.0, tone(150, 0.45, "saw", vol=0.15, decay=6.0, freq_end=48))
    t.add(0.04, tone(320, 0.24, "square", duty=0.25, vol=0.07, decay=11.0, freq_end=120))
    t.add(0.1, noise(0.28, vol=0.14, decay=11.0, seed=193, lp=0.5))
    return t.finish()


def main():
    music = {
        "title": music_title,
        "mossbrook": music_mossbrook,
        "interior": music_interior,
        "lab": music_lab,
        "vesper": music_vesper,
        "wilds": music_wilds,
        "quarry": music_quarry,
        "boss_guardian": music_boss_guardian,
        "boss_chronos": music_boss_chronos,
        "victory": music_victory,
    }
    for name, builder in music.items():
        samples, loop_len = builder()
        write_wav(os.path.join(MUSIC, name + ".wav"), samples)
        print("  loop %-14s %.3fs" % (name, loop_len))

    sfx = {
        "ui_move": sfx_ui_move, "ui_confirm": sfx_ui_confirm, "ui_cancel": sfx_ui_cancel,
        "ui_open": sfx_ui_open, "ui_close": sfx_ui_close,
        "dialogue_blip": sfx_dialogue_blip, "message": sfx_message,
        "quest_update": sfx_quest_update, "journal_open": sfx_journal_open,
        "door_open": sfx_door_open, "door_close": sfx_door_close, "chest_open": sfx_chest_open,
        "craft": sfx_craft, "recycle": sfx_recycle, "purchase": sfx_purchase,
        "sleep": sfx_sleep, "save": sfx_save, "load": sfx_load,
        "terminal": sfx_terminal, "pump_repair": sfx_pump_repair,
        "device_activate": sfx_device_activate, "switch_flip": sfx_switch_flip,
        "swing": sfx_swing, "hit": sfx_hit, "enemy_die": sfx_enemy_die,
        "energy_pulse": sfx_energy_pulse, "pulse_explode": sfx_pulse_explode,
        "spark_zap": sfx_spark_zap, "lance_thrust": sfx_lance_thrust,
        "maul_slam": sfx_maul_slam, "boomerang_throw": sfx_boomerang_throw,
        "luma_beam": sfx_luma_beam, "luma_tri": sfx_luma_tri,
        "shield": sfx_shield, "dodge": sfx_dodge, "switch": sfx_switch,
        "hurt": sfx_hurt, "death": sfx_death, "respawn": sfx_respawn,
        "heal": sfx_heal, "potion": sfx_potion, "pickup": sfx_pickup,
        "coin": sfx_coin, "item_gain": sfx_item_gain, "level_up": sfx_level_up,
        "slime_hop": sfx_slime_hop, "boss_roar": sfx_boss_roar, "boss_hit": sfx_boss_hit,
        "boss_defeat": sfx_boss_defeat, "gear_volley": sfx_gear_volley,
        "drone_alert": sfx_drone_alert, "drone_shot": sfx_drone_shot,
        "fishing_cast": sfx_fishing_cast, "fishing_catch": sfx_fishing_catch,
        "fish_escape": sfx_fish_escape, "train_whistle": sfx_train_whistle,
        "chapter_complete": sfx_chapter_complete,
        "frost_pick": sfx_frost_pick, "wisp_shot": sfx_wisp_shot, "golem_slam": sfx_golem_slam,
    }
    for name, builder in sfx.items():
        write_wav(os.path.join(SFX, name + ".wav"), builder())

    print("Generated %d music loops and %d sound effects." % (len(music), len(sfx)))


if __name__ == "__main__":
    main()
