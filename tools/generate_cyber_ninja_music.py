"""
Procedural Dark Glitch Cyber-Ninja Soundtrack Generator for Shadow Rift (Godot 4.7)
Generates 4 seamlessly looping 44.1 kHz stereo Ogg Vorbis tracks using NumPy, SciPy, and FFmpeg:
  1. menu_theme.ogg        ("Obsidian Cipher"        — 90 BPM, D Phrygian/Minor, 24 bars = 64.00s)
  2. combat_theme.ogg      ("Shadow Rift Protocol"   — 132 BPM, F# Phrygian, 32 bars = 58.18s)
  3. void_combat_theme.ogg ("Crimson Circuit"        — 138 BPM, E Harmonic/Phrygian, 32 bars = 55.65s)
  4. boss_theme.ogg        ("Sovereign of Fractures" — 150 BPM, C Phrygian Dominant, 32 bars = 51.20s)
"""

from __future__ import annotations

import math
import os
import subprocess
from typing import Optional
import numpy as np
import scipy.signal as signal
import scipy.io.wavfile as wavfile

SAMPLE_RATE = 44100
TAIL_SEC = 4.0
TAIL_SAMPLES = int(TAIL_SEC * SAMPLE_RATE)

OUTPUT_DIR = os.path.join(
    os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
    "assets", "audio", "music"
)


# =============================================================================
# MUSICAL UTILITIES & BAND-LIMITED OSCILLATORS
# =============================================================================

NOTE_MAP = {
    'C': 0, 'C#': 1, 'Db': 1, 'D': 2, 'D#': 3, 'Eb': 3,
    'E': 4, 'F': 5, 'F#': 6, 'Gb': 6, 'G': 7, 'G#': 8,
    'Ab': 8, 'A': 9, 'A#': 10, 'Bb': 10, 'B': 11,
}


def note_freq(name: str) -> float:
    letter = name[0]
    idx = 1
    if len(name) > 1 and name[1] in ('#', 'b'):
        letter = name[:2]
        idx = 2
    octave = int(name[idx:])
    midi = NOTE_MAP[letter] + (octave + 1) * 12
    return 440.0 * (2.0 ** ((midi - 69) / 12.0))


def bandlimited_saw(phase: np.ndarray, inst_freq: float, max_harmonics: int = 18) -> np.ndarray:
    """Additive sawtooth capped cleanly below Nyquist to avoid aliasing harshness."""
    nyq_cap = max(1, min(max_harmonics, int((SAMPLE_RATE * 0.42) / max(20.0, inst_freq))))
    out = np.zeros_like(phase, dtype=np.float64)
    for k in range(1, nyq_cap + 1):
        out += ((-1.0) ** (k + 1)) * (1.0 / k) * np.sin(k * phase)
    return out * (2.0 / math.pi)


def bandlimited_square(phase: np.ndarray, inst_freq: float, max_harmonics: int = 15) -> np.ndarray:
    nyq_cap = max(1, min(max_harmonics, int((SAMPLE_RATE * 0.42) / max(20.0, inst_freq))))
    out = np.zeros_like(phase, dtype=np.float64)
    for k in range(1, nyq_cap + 1, 2):
        out += (1.0 / k) * np.sin(k * phase)
    return out * (4.0 / math.pi)


def pan_stereo(mono: np.ndarray, pan: float) -> tuple[np.ndarray, np.ndarray]:
    """Constant-power stereo panning (-1.0 left .. +1.0 right)."""
    p = max(-1.0, min(1.0, pan))
    angle = (p + 1.0) * (math.pi / 4.0)
    return mono * math.cos(angle), mono * math.sin(angle)


def butter_filter(audio: np.ndarray, cutoff_hz: float, btype: str = 'lowpass', order: int = 2) -> np.ndarray:
    nyq = SAMPLE_RATE * 0.5
    norm = max(0.001, min(0.95, cutoff_hz / nyq))
    sos = signal.butter(order, norm, btype=btype, output='sos')
    return signal.sosfilt(sos, audio)


def dynamic_lowpass(audio: np.ndarray, cutoff_env: np.ndarray, q: float = 1.4) -> np.ndarray:
    """Block-smoothed time-varying resonant 2-pole lowpass filter (fast & musical)."""
    block = 512
    n = len(audio)
    out = np.zeros(n, dtype=np.float64)
    nyq = SAMPLE_RATE * 0.5
    z1 = 0.0
    z2 = 0.0
    # Use piecewise constant biquad blocks over 256 samples (~5.8 ms) with state continuity
    for start in range(0, n, block):
        end = min(n, start + block)
        fc = float(np.mean(cutoff_env[start:end]))
        fc = max(35.0, min(nyq * 0.85, fc))
        w0 = 2.0 * math.pi * fc / SAMPLE_RATE
        cos_w0 = math.cos(w0)
        alpha = math.sin(w0) / (2.0 * max(0.5, q))
        b0 = (1.0 - cos_w0) * 0.5
        b1 = 1.0 - cos_w0
        b2 = b0
        a0 = 1.0 + alpha
        a1 = -2.0 * cos_w0
        a2 = 1.0 - alpha
        b = np.array([b0 / a0, b1 / a0, b2 / a0], dtype=np.float64)
        a = np.array([1.0, a1 / a0, a2 / a0], dtype=np.float64)
        seg, zf = signal.lfilter(b, a, audio[start:end], zi=np.array([z1, z2]))
        out[start:end] = seg
        z1, z2 = float(zf[0]), float(zf[1])
    return out


# =============================================================================
# CYBER-NINJA INSTRUMENT SYNTHESIZERS
# =============================================================================

def synth_reese_bass(
    freq: float,
    duration: float,
    cutoff_start: float = 220.0,
    cutoff_end: float = 520.0,
    drive: float = 2.4,
    velocity: float = 0.75,
) -> tuple[np.ndarray, np.ndarray]:
    """Gritty dark cyberpunk Reese bass with stereo detune above sub & filter sweep."""
    n = max(1, int(duration * SAMPLE_RATE))
    t = np.linspace(0.0, duration, n, endpoint=False)
    lfo = np.sin(2.0 * math.pi * 0.45 * t) * 0.0025

    sub = 0.65 * np.sin(2.0 * math.pi * freq * t)
    saws_l = np.zeros(n, dtype=np.float64)
    saws_r = np.zeros(n, dtype=np.float64)
    for detune, pan in [(-0.009, -0.55), (-0.003, -0.2), (0.003, 0.2), (0.009, 0.55)]:
        inst = freq * (1.0 + detune + lfo * (1.0 if detune > 0 else -1.0))
        ph = 2.0 * math.pi * np.cumsum(inst) / SAMPLE_RATE
        w = bandlimited_saw(ph, freq, max_harmonics=14)
        pl, pr = pan_stereo(w, pan)
        saws_l += pl * 0.35
        saws_r += pr * 0.35

    cutoff_curve = np.linspace(cutoff_start, cutoff_end, n) + 90.0 * np.sin(2.0 * math.pi * 0.5 * t)
    saws_l = dynamic_lowpass(saws_l, np.clip(cutoff_curve, 70.0, 4000.0), q=2.1)
    saws_r = dynamic_lowpass(saws_r, np.clip(cutoff_curve, 70.0, 4000.0), q=2.1)

    l = np.tanh((saws_l + sub) * drive) / math.tanh(drive)
    r = np.tanh((saws_r + sub) * drive) / math.tanh(drive)

    att = min(n // 3, int(0.06 * SAMPLE_RATE))
    rel = min(n // 3, int(0.12 * SAMPLE_RATE))
    env = np.ones(n, dtype=np.float64)
    if att > 0:
        env[:att] = np.linspace(0.0, 1.0, att)
    if rel > 0:
        env[-rel:] = np.linspace(1.0, 0.0, rel)
    return l * env * velocity, r * env * velocity


def synth_acid_bass(
    freq: float,
    duration: float,
    accent: bool = False,
    drive: float = 2.8,
    velocity: float = 0.75,
) -> np.ndarray:
    """Punchy 16th-note darksynth / acid bass pluck with tight resonant sweep."""
    n = max(1, int(duration * SAMPLE_RATE))
    t = np.linspace(0.0, duration, n, endpoint=False)
    ph = 2.0 * math.pi * freq * t
    saw = bandlimited_saw(ph, freq, max_harmonics=16)
    sq = bandlimited_square(ph * 0.5, freq * 0.5, max_harmonics=10)
    raw = 0.72 * saw + 0.38 * sq

    peak_fc = 2400.0 if accent else 1350.0
    base_fc = 140.0 if accent else 110.0
    decay_rate = 18.0 if not accent else 12.0
    fc_env = base_fc + (peak_fc - base_fc) * np.exp(-decay_rate * t)
    filt = dynamic_lowpass(raw, fc_env, q=2.8 if accent else 2.0)

    driven = np.tanh(filt * drive) / math.tanh(drive)
    sub = 0.45 * np.sin(ph) * np.exp(-5.0 * t)
    out = driven + sub

    att = min(n, int(0.004 * SAMPLE_RATE))
    rel = min(n // 2, int(0.035 * SAMPLE_RATE))
    env = np.exp(-3.8 * t)
    if att > 0:
        env[:att] *= np.linspace(0.0, 1.0, att)
    if rel > 0:
        env[-rel:] *= np.linspace(1.0, 0.0, rel)
    return out * env * velocity


def synth_cyber_shamisen(
    freq: float,
    duration: float,
    velocity: float = 0.7,
    bend_semitones: float = 0.0,
    brightness: float = 0.85,
    rng: np.random.Generator | None = None,
) -> np.ndarray:
    """
    Fast block-vectorized Karplus-Strong plucked shamisen/koto string
    layered with an FM metallic cyber-pick transient.
    """
    if rng is None:
        rng = np.random.default_rng(42)

    # Slight pitch bend oversampling trick if bend != 0
    n_out = max(1, int(duration * SAMPLE_RATE))
    period = max(4, int(round(SAMPLE_RATE / max(40.0, freq))))
    exact_sr = period * freq
    n_sim = int(math.ceil(duration * exact_sr)) + period

    # Pick excitation: sharp noise + bright impulse (binaural shamisen plectrum snap)
    exc = rng.uniform(-1.0, 1.0, period) * 0.85
    exc += 0.35 * np.sin(2.0 * math.pi * np.linspace(0.0, 2.5, period))
    exc = exc - np.mean(exc)

    buf = exc.copy()
    blocks = [buf.copy()]
    num_periods = max(1, int(math.ceil(n_sim / period)))
    damping = 0.989 - (1.0 - brightness) * 0.014
    lp_mix = 0.46 + 0.14 * brightness

    for _ in range(num_periods):
        # Asymmetric averaging lowpass for authentic string harmonic roll-off
        shifted = np.roll(buf, 1)
        buf = damping * (lp_mix * buf + (1.0 - lp_mix) * shifted)
        blocks.append(buf.copy())

    raw_string = np.concatenate(blocks)[:n_sim]

    # Resample with optional shamisen pitch-bend curve
    t_out = np.linspace(0.0, duration, n_out, endpoint=False)
    if abs(bend_semitones) > 0.01:
        bend_ratio = 2.0 ** ((bend_semitones * np.exp(-10.0 * t_out)) / 12.0)
        sample_positions = np.cumsum(bend_ratio * (exact_sr / SAMPLE_RATE))
    else:
        sample_positions = t_out * exact_sr
    sample_positions = np.clip(sample_positions, 0.0, len(raw_string) - 1.001)
    string_audio = np.interp(sample_positions, np.arange(len(raw_string)), raw_string)

    # Metallic FM cyber transient (short sharp pluck edge)
    fm_mod = np.sin(2.0 * math.pi * (freq * 3.5) * t_out) * 1.8 * np.exp(-42.0 * t_out)
    fm_click = np.sin(2.0 * math.pi * (freq * 2.0) * t_out + fm_mod) * np.exp(-32.0 * t_out) * 0.25

    combined = butter_filter(string_audio + fm_click, 180.0, btype='highpass', order=2)
    rel = min(n_out // 2, int(0.08 * SAMPLE_RATE))
    if rel > 0:
        combined[-rel:] *= np.linspace(1.0, 0.0, rel)
    peak = np.max(np.abs(combined)) + 1e-9
    return (combined / peak) * velocity


def synth_dark_pad(
    notes: list[str],
    duration: float,
    cutoff_hz: float = 1100.0,
    velocity: float = 0.45,
) -> tuple[np.ndarray, np.ndarray]:
    """Dark cinematic cyberpunk synth pad with slow filter movement and wide stereo."""
    n = max(1, int(duration * SAMPLE_RATE))
    t = np.linspace(0.0, duration, n, endpoint=False)
    left = np.zeros(n, dtype=np.float64)
    right = np.zeros(n, dtype=np.float64)

    for note in notes:
        f0 = note_freq(note)
        for detune, pan in [(-0.005, -0.7), (0.0, 0.0), (0.005, 0.7)]:
            f = f0 * (1.0 + detune)
            ph = 2.0 * math.pi * f * t
            w = 0.65 * bandlimited_saw(ph, f, max_harmonics=10) + 0.35 * np.sin(ph)
            pl, pr = pan_stereo(w, pan)
            left += pl
            right += pr

    fc_lfo = cutoff_hz * (0.78 + 0.28 * np.sin(2.0 * math.pi * 0.22 * t))
    left = dynamic_lowpass(left, fc_lfo, q=1.1)
    right = dynamic_lowpass(right, fc_lfo, q=1.1)

    att = min(n // 3, int(0.85 * SAMPLE_RATE))
    rel = min(n // 3, int(1.0 * SAMPLE_RATE))
    env = np.ones(n, dtype=np.float64)
    if att > 0:
        env[:att] = 0.5 * (1.0 - np.cos(math.pi * np.linspace(0.0, 1.0, att)))
    if rel > 0:
        env[-rel:] = 0.5 * (1.0 + np.cos(math.pi * np.linspace(0.0, 1.0, rel)))

    peak = max(np.max(np.abs(left)), np.max(np.abs(right))) + 1e-9
    return (left / peak) * env * velocity, (right / peak) * env * velocity


def synth_cyber_lead(
    freq: float,
    duration: float,
    velocity: float = 0.55,
    vibrato: bool = True,
) -> tuple[np.ndarray, np.ndarray]:
    """Sharp darksynth lead with subtle vibrato, octave shimmer, and resonant bite."""
    n = max(1, int(duration * SAMPLE_RATE))
    t = np.linspace(0.0, duration, n, endpoint=False)
    vib = (0.005 * np.sin(2.0 * math.pi * 5.8 * t) * np.clip(t / 0.12, 0.0, 1.0)) if vibrato else 0.0

    l = np.zeros(n, dtype=np.float64)
    r = np.zeros(n, dtype=np.float64)
    for detune, pan in [(-0.006, -0.45), (0.006, 0.45)]:
        inst = freq * (1.0 + detune + vib)
        ph = 2.0 * math.pi * np.cumsum(inst) / SAMPLE_RATE
        w = 0.7 * bandlimited_saw(ph, freq, 14) + 0.3 * bandlimited_square(ph * 0.5, freq * 0.5, 8)
        pl, pr = pan_stereo(w, pan)
        l += pl
        r += pr

    fc_env = 900.0 + 2600.0 * np.exp(-9.0 * t)
    l = np.tanh(dynamic_lowpass(l, fc_env, q=1.7) * 1.6)
    r = np.tanh(dynamic_lowpass(r, fc_env, q=1.7) * 1.6)

    att = min(n, int(0.008 * SAMPLE_RATE))
    rel = min(n // 2, int(0.06 * SAMPLE_RATE))
    env = np.ones(n, dtype=np.float64)
    if att > 0:
        env[:att] = np.linspace(0.0, 1.0, att)
    if rel > 0:
        env[-rel:] = np.linspace(1.0, 0.0, rel)
    return l * env * velocity, r * env * velocity


def synth_braaam(freq: float, duration: float, velocity: float = 0.75) -> tuple[np.ndarray, np.ndarray]:
    """Menacing industrial cyber-brass hit for Boss Sovereign impacts."""
    n = max(1, int(duration * SAMPLE_RATE))
    t = np.linspace(0.0, duration, n, endpoint=False)
    pitch_drop = 1.0 + 0.04 * np.exp(-16.0 * t)
    l = np.zeros(n, dtype=np.float64)
    r = np.zeros(n, dtype=np.float64)

    for detune, pan in [(-0.012, -0.7), (-0.005, -0.3), (0.0, 0.0), (0.005, 0.3), (0.012, 0.7)]:
        inst = freq * pitch_drop * (1.0 + detune)
        ph = 2.0 * math.pi * np.cumsum(inst) / SAMPLE_RATE
        w = bandlimited_saw(ph, freq, 16)
        pl, pr = pan_stereo(w, pan)
        l += pl * 0.35
        r += pr * 0.35

    sub = 0.55 * np.sin(2.0 * math.pi * (freq * 0.5) * t)
    fc_env = 380.0 + 2200.0 * np.exp(-3.5 * t)
    l = np.tanh((dynamic_lowpass(l, fc_env, q=2.2) + sub) * 2.1)
    r = np.tanh((dynamic_lowpass(r, fc_env, q=2.2) + sub) * 2.1)

    att = min(n, int(0.018 * SAMPLE_RATE))
    rel = min(n // 2, int(0.35 * SAMPLE_RATE))
    env = np.exp(-1.1 * t)
    if att > 0:
        env[:att] *= np.linspace(0.0, 1.0, att)
    if rel > 0:
        env[-rel:] *= np.linspace(1.0, 0.0, rel)
    return l * env * velocity, r * env * velocity


# =============================================================================
# INDUSTRIAL / BREAKBEAT / GLITCH DRUM ENGINE
# =============================================================================

def synth_kick(duration: float = 0.32, punch: float = 1.0, velocity: float = 0.9) -> np.ndarray:
    n = max(1, int(duration * SAMPLE_RATE))
    t = np.linspace(0.0, duration, n, endpoint=False)
    f_inst = 42.0 + (145.0 * punch) * np.exp(-38.0 * t) + 22.0 * np.exp(-10.0 * t)
    ph = 2.0 * math.pi * np.cumsum(f_inst) / SAMPLE_RATE
    body = np.sin(ph) * np.exp(-8.5 * t)
    click = np.sin(2.0 * math.pi * 1900.0 * t) * np.exp(-260.0 * t) * 0.42
    kick = np.tanh((body + click) * 1.65)
    rel = min(n // 4, int(0.025 * SAMPLE_RATE))
    if rel > 0:
        kick[-rel:] *= np.linspace(1.0, 0.0, rel)
    return kick * velocity


def synth_snare(duration: float = 0.24, velocity: float = 0.78, rng: np.random.Generator | None = None) -> np.ndarray:
    if rng is None:
        rng = np.random.default_rng(7)
    n = max(1, int(duration * SAMPLE_RATE))
    t = np.linspace(0.0, duration, n, endpoint=False)
    f_body = 145.0 + 115.0 * np.exp(-42.0 * t)
    ph = 2.0 * math.pi * np.cumsum(f_body) / SAMPLE_RATE
    body = np.sin(ph) * np.exp(-18.0 * t) * 0.65

    noise = rng.normal(0.0, 1.0, n)
    wires = butter_filter(noise, 1450.0, btype='highpass', order=2)
    wires = butter_filter(wires, 8200.0, btype='lowpass', order=2)
    wires *= np.exp(-14.5 * t) * 0.85

    metallic = (np.sin(2.0 * math.pi * 390.0 * t) + 0.5 * np.sin(2.0 * math.pi * 635.0 * t)) * np.exp(-34.0 * t) * 0.22
    snare = np.tanh((body + wires + metallic) * 1.45)
    rel = min(n // 4, int(0.02 * SAMPLE_RATE))
    if rel > 0:
        snare[-rel:] *= np.linspace(1.0, 0.0, rel)
    return snare * velocity


def synth_hihat(open_hat: bool = False, velocity: float = 0.42, rng: np.random.Generator | None = None) -> np.ndarray:
    if rng is None:
        rng = np.random.default_rng(19)
    dur = 0.26 if open_hat else 0.065
    n = max(1, int(dur * SAMPLE_RATE))
    t = np.linspace(0.0, dur, n, endpoint=False)
    ratios = [1.0, 1.342, 1.671, 2.13, 2.89, 3.41]
    metal = np.zeros(n, dtype=np.float64)
    for r in ratios:
        metal += np.sign(np.sin(2.0 * math.pi * (310.0 * r) * t))
    noise = rng.normal(0.0, 1.0, n)
    mixed = butter_filter(0.55 * (metal / len(ratios)) + 0.45 * noise, 6200.0, btype='highpass', order=2)
    decay = 14.0 if open_hat else 68.0
    env = np.exp(-decay * t)
    att = min(n, int(0.0015 * SAMPLE_RATE))
    if att > 0:
        env[:att] *= np.linspace(0.0, 1.0, att)
    return mixed * env * velocity


def synth_taiko(duration: float = 0.85, velocity: float = 0.8) -> np.ndarray:
    n = max(1, int(duration * SAMPLE_RATE))
    t = np.linspace(0.0, duration, n, endpoint=False)
    f_inst = 54.0 + 75.0 * np.exp(-22.0 * t)
    ph = 2.0 * math.pi * np.cumsum(f_inst) / SAMPLE_RATE
    boom = (np.sin(ph) + 0.35 * np.sin(2.0 * ph)) * np.exp(-4.2 * t)
    snap = np.sin(2.0 * math.pi * 420.0 * t) * np.exp(-65.0 * t) * 0.25
    return np.tanh((boom + snap) * 1.4) * velocity


def synth_glitch_burst(
    duration: float,
    base_freq: float = 520.0,
    velocity: float = 0.35,
    rng: np.random.Generator | None = None,
) -> tuple[np.ndarray, np.ndarray]:
    """Short digital cyber-glitch stutter burst (sample-and-hold + bitcrush)."""
    if rng is None:
        rng = np.random.default_rng(99)
    n = max(1, int(duration * SAMPLE_RATE))
    t = np.linspace(0.0, duration, n, endpoint=False)
    carrier = np.sin(2.0 * math.pi * base_freq * t + 4.0 * np.sin(2.0 * math.pi * (base_freq * 2.71) * t))
    hold = max(4, int(rng.integers(6, 22)))
    idx = (np.arange(n) // hold) * hold
    crushed = np.round(carrier[idx] * 6.0) / 6.0
    env = np.exp(-14.0 * t)
    pan = float(rng.uniform(-0.85, 0.85))
    return pan_stereo(crushed * env * velocity, pan)


# =============================================================================
# TRACK MIXING, GLITCH SLICER, SEAMLESS REVERB & MASTERING
# =============================================================================

class TrackBuilder:
    """Multi-bus stereo mixer with sidechain compression, glitch cuts, and seamless loop tail wrapping."""

    def __init__(self, bpm: float, bars: int, seed: int = 101):
        self.bpm = bpm
        self.bars = bars
        self.beat_sec = 60.0 / bpm
        self.bar_sec = 4.0 * self.beat_sec
        self.step16_sec = self.beat_sec / 4.0
        self.total_sec = bars * self.bar_sec
        self.total_samples = int(round(self.total_sec * SAMPLE_RATE))
        self.buf_samples = self.total_samples + TAIL_SAMPLES
        self.rng = np.random.default_rng(seed)

        # Separate stems for sidechain & reverb routing
        self.drums_l = np.zeros(self.buf_samples, dtype=np.float64)
        self.drums_r = np.zeros(self.buf_samples, dtype=np.float64)
        self.bass_l = np.zeros(self.buf_samples, dtype=np.float64)
        self.bass_r = np.zeros(self.buf_samples, dtype=np.float64)
        self.music_l = np.zeros(self.buf_samples, dtype=np.float64)
        self.music_r = np.zeros(self.buf_samples, dtype=np.float64)
        self.sidechain_hits: list[float] = []

    def _add(self, bus_l: np.ndarray, bus_r: np.ndarray, l: np.ndarray, r: np.ndarray, start_sec: float) -> None:
        s0 = int(round(start_sec * SAMPLE_RATE))
        if s0 < 0:
            l = l[-s0:]
            r = r[-s0:]
            s0 = 0
        s1 = min(self.buf_samples, s0 + len(l))
        cnt = s1 - s0
        if cnt > 0:
            bus_l[s0:s1] += l[:cnt]
            bus_r[s0:s1] += r[:cnt]

    def add_drum_mono(self, mono: np.ndarray, start_sec: float, pan: float = 0.0, is_kick: bool = False) -> None:
        l, r = pan_stereo(mono, pan)
        self._add(self.drums_l, self.drums_r, l, r, start_sec)
        if is_kick:
            self.sidechain_hits.append(start_sec)

    def add_drum_stereo(self, l: np.ndarray, r: np.ndarray, start_sec: float) -> None:
        self._add(self.drums_l, self.drums_r, l, r, start_sec)

    def add_bass(self, l: np.ndarray, r: np.ndarray, start_sec: float) -> None:
        self._add(self.bass_l, self.bass_r, l, r, start_sec)

    def add_music(self, l: np.ndarray, r: np.ndarray, start_sec: float) -> None:
        self._add(self.music_l, self.music_r, l, r, start_sec)

    def add_music_mono(self, mono: np.ndarray, start_sec: float, pan: float = 0.0) -> None:
        l, r = pan_stereo(mono, pan)
        self._add(self.music_l, self.music_r, l, r, start_sec)

    def apply_glitch_stutter(self, start_sec: float, slice_sec: float, repeats: int, bitcrush: int = 0) -> None:
        """Buffer-repeat / bitcrush stutter on the music bus for genuine cyber-glitch transitions."""
        s0 = int(round(start_sec * SAMPLE_RATE))
        slen = max(64, int(round(slice_sec * SAMPLE_RATE)))
        if s0 + slen >= self.total_samples:
            return
        snip_l = self.music_l[s0:s0 + slen].copy()
        snip_r = self.music_r[s0:s0 + slen].copy()
        if bitcrush > 0:
            levels = float(2 ** bitcrush)
            snip_l = np.round(snip_l * levels) / levels
            snip_r = np.round(snip_r * levels) / levels
        fade = min(48, slen // 4)
        if fade > 0:
            win = np.ones(slen)
            win[:fade] = np.linspace(0.0, 1.0, fade)
            win[-fade:] = np.linspace(1.0, 0.0, fade)
            snip_l *= win
            snip_r *= win

        for rep in range(repeats):
            dst = s0 + rep * slen
            end = min(self.buf_samples, dst + slen)
            cnt = end - dst
            if cnt <= 0:
                break
            att = 1.0 - 0.12 * rep
            # Alternate stereo jitter on glitch repeats
            if rep % 2 == 1:
                self.music_l[dst:end] = snip_r[:cnt] * att * 0.9
                self.music_r[dst:end] = snip_l[:cnt] * att * 1.05
            else:
                self.music_l[dst:end] = snip_l[:cnt] * att * 1.05
                self.music_r[dst:end] = snip_r[:cnt] * att * 0.9

    def _sidechain_envelope(self, depth: float = 0.55, release_sec: float = 0.13) -> np.ndarray:
        env = np.ones(self.buf_samples, dtype=np.float64)
        rel_n = int(release_sec * SAMPLE_RATE)
        att_n = int(0.004 * SAMPLE_RATE)
        shape = np.ones(att_n + rel_n, dtype=np.float64)
        if att_n > 0:
            shape[:att_n] = np.linspace(1.0, 1.0 - depth, att_n)
        shape[att_n:] = (1.0 - depth) + depth * (1.0 - np.exp(-4.5 * np.linspace(0.0, 1.0, rel_n)))
        for hit_sec in self.sidechain_hits:
            s0 = int(round(hit_sec * SAMPLE_RATE))
            s1 = min(self.buf_samples, s0 + len(shape))
            cnt = s1 - s0
            if cnt > 0:
                env[s0:s1] = np.minimum(env[s0:s1], shape[:cnt])
        return env

    def _apply_tempo_delay_and_reverb(
        self,
        l: np.ndarray,
        r: np.ndarray,
        delay_wet: float = 0.22,
        reverb_wet: float = 0.24,
    ) -> tuple[np.ndarray, np.ndarray]:
        """Ping-pong eighth/dotted-eighth delay + multi-tap diffused dark cyber reverb."""
        out_l = l.copy()
        out_r = r.copy()

        # Tempo-synced ping-pong delay (3/16 dotted feel)
        d1 = int(round(self.step16_sec * 3 * SAMPLE_RATE))
        d2 = int(round(self.step16_sec * 6 * SAMPLE_RATE))
        d3 = int(round(self.step16_sec * 9 * SAMPLE_RATE))
        hp_l = butter_filter(l, 280.0, 'highpass', 2)
        hp_r = butter_filter(r, 280.0, 'highpass', 2)
        hp_l = butter_filter(hp_l, 4800.0, 'lowpass', 2)
        hp_r = butter_filter(hp_r, 4800.0, 'lowpass', 2)

        for delay_samp, gain, flip in [(d1, 0.55, True), (d2, 0.30, False), (d3, 0.16, True)]:
            if 0 < delay_samp < self.buf_samples:
                src_l = hp_r if flip else hp_l
                src_r = hp_l if flip else hp_r
                out_l[delay_samp:] += src_l[:-delay_samp] * (delay_wet * gain)
                out_r[delay_samp:] += src_r[:-delay_samp] * (delay_wet * gain)

        # Multi-tap diffused dark room/cyber-cavern reverb
        rev_src_l = butter_filter(butter_filter(l, 240.0, 'highpass', 2), 5400.0, 'lowpass', 2)
        rev_src_r = butter_filter(butter_filter(r, 240.0, 'highpass', 2), 5400.0, 'lowpass', 2)
        taps_ms = [29, 43, 61, 89, 127, 179, 241, 317, 419, 541]
        for idx, ms in enumerate(taps_ms):
            ds = int(round((ms / 1000.0) * SAMPLE_RATE))
            if ds >= self.buf_samples:
                continue
            g = reverb_wet * (0.34 * (0.76 ** idx))
            if idx % 2 == 0:
                out_l[ds:] += rev_src_l[:-ds] * g
                out_r[ds:] += rev_src_r[:-ds] * (g * 0.85)
            else:
                out_l[ds:] += rev_src_r[:-ds] * (g * 0.85)
                out_r[ds:] += rev_src_l[:-ds] * g
        return out_l, out_r

    def render_ogg(self, out_ogg_path: str, sidechain_depth: float = 0.52, reverb_wet: float = 0.24) -> None:
        sc = self._sidechain_envelope(depth=sidechain_depth, release_sec=0.125)
        bass_l = self.bass_l * sc
        bass_r = self.bass_r * sc
        music_l, music_r = self._apply_tempo_delay_and_reverb(
            self.music_l * (0.35 + 0.65 * sc),
            self.music_r * (0.35 + 0.65 * sc),
            delay_wet=0.20,
            reverb_wet=reverb_wet,
        )

        # Light room glue on drums (excluding deep sub kick)
        drum_verb_l = butter_filter(self.drums_l, 420.0, 'highpass', 2)
        drum_verb_r = butter_filter(self.drums_r, 420.0, 'highpass', 2)
        d_tap = int(0.037 * SAMPLE_RATE)
        drums_l = self.drums_l.copy()
        drums_r = self.drums_r.copy()
        drums_l[d_tap:] += drum_verb_r[:-d_tap] * 0.11
        drums_r[d_tap:] += drum_verb_l[:-d_tap] * 0.11

        mix_l = drums_l + bass_l + music_l
        mix_r = drums_r + bass_r + music_r

        # Fold reverb/delay tail back into loop start for seamless zero-click looping!
        loop_l = mix_l[:self.total_samples].copy()
        loop_r = mix_r[:self.total_samples].copy()
        tail_len = min(TAIL_SAMPLES, self.total_samples)
        loop_l[:tail_len] += mix_l[self.total_samples:self.total_samples + tail_len]
        loop_r[:tail_len] += mix_r[self.total_samples:self.total_samples + tail_len]

        # Micro 4ms seam blend at exact wrap boundary
        seam = min(180, self.total_samples // 10)
        if seam > 0:
            fade = np.linspace(0.0, 1.0, seam)
            end_l = loop_l[-seam:].copy()
            end_r = loop_r[-seam:].copy()
            loop_l[:seam] = loop_l[:seam] * fade + end_l * (1.0 - fade) * 0.15
            loop_r[:seam] = loop_r[:seam] * fade + end_r * (1.0 - fade) * 0.15

        # Preserve transient punch: scale by 99.5th percentile headroom before gentle soft-clip
        ref_peak = max(
            float(np.percentile(np.abs(loop_l), 99.5)),
            float(np.percentile(np.abs(loop_r), 99.5)),
            1e-9,
        )
        loop_l = np.tanh((loop_l / ref_peak) * 0.85)
        loop_r = np.tanh((loop_r / ref_peak) * 0.85)
        peak = max(float(np.max(np.abs(loop_l))), float(np.max(np.abs(loop_r))), 1e-9)
        target = 0.84
        loop_l = (loop_l / peak) * target
        loop_r = (loop_r / peak) * target

        stereo = np.vstack((loop_l, loop_r)).T
        pcm16 = np.clip(stereo * 32767.0, -32768.0, 32767.0).astype(np.int16)

        os.makedirs(os.path.dirname(out_ogg_path), exist_ok=True)
        tmp_wav = out_ogg_path + ".tmp.wav"
        wavfile.write(tmp_wav, SAMPLE_RATE, pcm16)

        cmd = [
            "ffmpeg", "-y", "-i", tmp_wav,
            "-af", "equalizer=f=95:width_type=o:w=1.2:g=1.2,equalizer=f=8500:width_type=o:w=1.4:g=1.3,volume=-3.5dB,alimiter=limit=0.84:level=disabled:attack=3:release=50",
            "-codec:a", "libvorbis", "-q:a", "6",
            out_ogg_path,
        ]
        res = subprocess.run(cmd, capture_output=True, text=True)
        if os.path.exists(tmp_wav):
            os.remove(tmp_wav)
        if res.returncode != 0:
            raise RuntimeError(f"FFmpeg encode failed for {out_ogg_path}:\n{res.stderr}")
        print(f"Generated {os.path.basename(out_ogg_path)} ({self.total_sec:.2f}s, {os.path.getsize(out_ogg_path):,} bytes)")


# =============================================================================
# TRACK 1: MENU THEME ("OBSIDIAN CIPHER" — 90 BPM, D PHRYGIAN/MINOR, 24 BARS)
# =============================================================================

def build_menu_theme(out_path: str) -> None:
    tb = TrackBuilder(bpm=90.0, bars=24, seed=11)
    chord_prog = [
        ('D2',  ['D3', 'F3', 'A3', 'E4'],  320.0, 560.0),
        ('D2',  ['D3', 'F3', 'A3', 'C4'],  420.0, 260.0),
        ('Bb1', ['Bb2', 'D3', 'F3', 'A3'], 240.0, 480.0),
        ('C2',  ['C3', 'Eb3', 'G3', 'Bb3'], 300.0, 440.0),
    ]

    # Reese bass & Obsidian dark pads (bars 0..23)
    for bar in range(0, 24, 2):
        root, pad_notes, c0, c1 = chord_prog[(bar // 2) % len(chord_prog)]
        t0 = bar * tb.bar_sec
        dur = 2.0 * tb.bar_sec
        bl, br = synth_reese_bass(note_freq(root), dur, cutoff_start=c0, cutoff_end=c1, drive=2.0, velocity=0.58)
        tb.add_bass(bl, br, t0)
        if bar >= 4:
            pad_vel = 0.40 if bar < 16 else 0.48
            pl, pr = synth_dark_pad(pad_notes, dur, cutoff_hz=850.0 if bar < 16 else 1250.0, velocity=pad_vel)
            tb.add_music(pl, pr, t0)

    # Sparse stealth cyber-shamisen motif
    motif_a = [
        (0.0, 'D4', 0.0), (1.5, 'A4', 0.0), (2.5, 'Bb4', -1.0), (3.5, 'F4', 0.0),
        (5.0, 'D4', 0.0), (6.5, 'Eb4', 1.0), (7.5, 'C4', 0.0),
    ]
    motif_b = [
        (0.0, 'D5', 0.0), (1.0, 'C5', 0.0), (1.5, 'Bb4', -1.0), (2.5, 'A4', 0.0),
        (4.0, 'F4', 0.0), (5.0, 'G4', 0.0), (6.0, 'Eb4', 0.0), (7.0, 'D4', 0.0),
    ]
    for phrase in range(12):
        p_t0 = phrase * 2.0 * tb.bar_sec
        seq = motif_a if phrase % 2 == 0 else motif_b
        if phrase == 0 or phrase == 11:
            seq = motif_a[:5]
        for beat_off, n_name, bend in seq:
            note_t = p_t0 + beat_off * tb.beat_sec
            sham = synth_cyber_shamisen(
                note_freq(n_name), 1.9, velocity=0.58, bend_semitones=bend, brightness=0.82, rng=tb.rng
            )
            pan = -0.35 if (phrase % 2 == 0) else 0.35
            tb.add_music_mono(sham, note_t, pan=pan)

    # Minimal stealth industrial drums + deep taiko hits (bars 4..23)
    for bar in range(24):
        t0 = bar * tb.bar_sec
        if bar % 4 == 0:
            tb.add_drum_mono(synth_taiko(1.2, velocity=0.68), t0, pan=0.0, is_kick=True)
        if bar >= 8:
            # Half-time dark cyberpunk pulse
            for b_off, vel in [(0.0, 0.78), (2.5, 0.64)]:
                tb.add_drum_mono(synth_kick(0.32, punch=0.85, velocity=vel), t0 + b_off * tb.beat_sec, is_kick=True)
            tb.add_drum_mono(synth_snare(0.22, velocity=0.48, rng=tb.rng), t0 + 2.0 * tb.beat_sec, pan=-0.05)
        if bar >= 4:
            for s in range(16):
                if s % 2 == 0 or (bar >= 16 and s in (7, 13, 15)):
                    hv = 0.22 if s % 4 == 0 else 0.13
                    tb.add_drum_mono(synth_hihat(open_hat=(s == 14 and bar >= 16), velocity=hv, rng=tb.rng),
                                     t0 + s * tb.step16_sec, pan=0.28 if s % 2 else -0.28)
        # Subtle cyber glitch ticks on phrase ends
        if bar in (3, 7, 11, 15, 19, 23):
            gl, gr = synth_glitch_burst(0.14, base_freq=740.0 if bar % 8 == 7 else 480.0, velocity=0.25, rng=tb.rng)
            tb.add_music(gl, gr, t0 + 3.5 * tb.beat_sec)
            tb.apply_glitch_stutter(t0 + 3.5 * tb.beat_sec, tb.step16_sec * 0.5, 4, bitcrush=5)

    tb.render_ogg(out_path, sidechain_depth=0.40, reverb_wet=0.30)


# =============================================================================
# TRACK 2: ARENA COMBAT ("SHADOW RIFT PROTOCOL" — 132 BPM, F# PHRYGIAN, 32 BARS)
# =============================================================================

def build_combat_theme(out_path: str) -> None:
    tb = TrackBuilder(bpm=132.0, bars=32, seed=22)

    # 8-bar progression in F# Phrygian: F# -> G -> D -> E/C#
    roots_by_bar = [
        'F#1', 'F#1', 'G1', 'G1', 'D1', 'D1', 'E1', 'C#1'
    ]
    pad_chords = [
        ['F#3', 'A3', 'C#4', 'G4'],
        ['G3', 'B3', 'D4', 'F#4'],
        ['D3', 'F#3', 'A3', 'E4'],
        ['C#3', 'E3', 'G#3', 'B3'],
    ]

    # Driving 16th-note acid bass + sub Reese bed
    for bar in range(32):
        t0 = bar * tb.bar_sec
        root_note = roots_by_bar[bar % 8]
        r_freq = note_freq(root_note)
        is_breakdown = 16 <= bar <= 19
        is_riser = 20 <= bar <= 23

        if is_breakdown:
            # Moody Reese bass during breakdown
            bl, br = synth_reese_bass(r_freq, tb.bar_sec, 180.0, 380.0, drive=2.2, velocity=0.62)
            tb.add_bass(bl, br, t0)
        else:
            # 16th-note darksynth pumping bass pattern
            pattern = [1, 0, 1, 1,  1, 0, 2, 0,  1, 1, 0, 1,  2, 0, 1, 2]
            for s, mode in enumerate(pattern):
                if mode == 0:
                    continue
                if is_riser and s % 2 == 1 and bar < 22:
                    continue
                f = r_freq * (2.0 if mode == 2 else 1.0)
                accent = (s in (3, 6, 12, 15))
                b = synth_acid_bass(f, tb.step16_sec * 1.15, accent=accent, drive=2.7, velocity=0.72)
                tb.add_bass(b, b, t0 + s * tb.step16_sec)

        # Dark cyber pads from bar 8 onward
        if bar >= 8 and bar % 2 == 0:
            ch = pad_chords[(bar // 2) % 4]
            cutoff = 950.0 + (450.0 if bar >= 24 else 0.0)
            pl, pr = synth_dark_pad(ch, 2.0 * tb.bar_sec, cutoff_hz=cutoff, velocity=0.34)
            tb.add_music(pl, pr, t0)

    # Cyber-Shamisen relentless arpeggio riff (bars 0..15, 24..31)
    riff_notes = ['F#4', 'A4', 'C#5', 'G4', 'F#4', 'D5', 'C#5', 'A4',
                  'F#4', 'G4', 'A4', 'E5', 'D5', 'C#5', 'G4', 'F#4']
    for bar in range(32):
        if 16 <= bar <= 21:
            continue
        t0 = bar * tb.bar_sec
        for s in range(16):
            if s in (0, 2, 3, 6, 8, 10, 11, 14) or (bar >= 24 and s in (4, 12, 15)):
                n_name = riff_notes[(s + bar * 3) % len(riff_notes)]
                bend = -1.0 if s == 14 else 0.0
                sham = synth_cyber_shamisen(
                    note_freq(n_name), 0.55, velocity=0.48, bend_semitones=bend, brightness=0.92, rng=tb.rng
                )
                tb.add_music_mono(sham, t0 + s * tb.step16_sec, pan=-0.32 if s % 4 < 2 else 0.32)

    # Soaring darksynth lead (bars 8..15 and climax bars 24..31)
    lead_phrase = [
        (0.0, 'F#5', 0.75), (1.5, 'G5', 0.5), (2.0, 'A5', 1.25), (3.5, 'G5', 0.5),
        (4.0, 'F#5', 1.0), (5.0, 'E5', 1.0), (6.0, 'D5', 1.0), (7.0, 'C#5', 0.9),
    ]
    for bar_start in [8, 12, 24, 28]:
        t0 = bar_start * tb.bar_sec
        for beat_off, n_name, beat_dur in lead_phrase:
            ll, lr = synth_cyber_lead(note_freq(n_name), beat_dur * tb.beat_sec, velocity=0.38)
            tb.add_music(ll, lr, t0 + beat_off * tb.beat_sec)

    # Industrial 4-on-the-floor + glitch breakbeat drums
    for bar in range(32):
        t0 = bar * tb.bar_sec
        if 16 <= bar <= 19:
            # Breakdown: sparse taiko & glitch ticks
            if bar % 2 == 0:
                tb.add_drum_mono(synth_taiko(0.9, velocity=0.72), t0, is_kick=True)
            for s in [0, 4, 8, 12, 14]:
                tb.add_drum_mono(synth_hihat(open_hat=(s == 14), velocity=0.22, rng=tb.rng),
                                 t0 + s * tb.step16_sec, pan=0.35 if s % 4 else -0.35)
            continue

        if 20 <= bar <= 23:
            # Snare build-up into climax!
            div = 2 if bar < 22 else 1
            for s in range(0, 16, div):
                vel = 0.30 + 0.48 * ((bar - 20) * 16 + s) / 64.0
                tb.add_drum_mono(synth_snare(0.18, velocity=vel, rng=tb.rng), t0 + s * tb.step16_sec)
            if bar == 23:
                tb.apply_glitch_stutter(t0 + 3.0 * tb.beat_sec, tb.step16_sec * 0.5, 6, bitcrush=4)
            continue

        # Driving kick on every beat + extra syncopation
        kick_steps = [0, 4, 8, 12] + ([14] if bar % 4 == 3 else [])
        for s in kick_steps:
            tb.add_drum_mono(synth_kick(0.30, punch=1.0, velocity=0.90), t0 + s * tb.step16_sec, is_kick=True)

        # Crisp snare on 2 and 4 (+ ghost notes)
        for s, sv in [(4, 0.78), (12, 0.82)] + ([(15, 0.42)] if bar % 2 == 1 else []):
            tb.add_drum_mono(synth_snare(0.22, velocity=sv, rng=tb.rng), t0 + s * tb.step16_sec)

        # Tight 16th hi-hats
        for s in range(16):
            if bar < 4 and s % 2 == 1:
                continue
            is_open = (s in (2, 10) and bar >= 24) or (s == 14 and bar % 2 == 0)
            hv = 0.34 if s % 4 == 2 else (0.24 if s % 2 == 0 else 0.14)
            tb.add_drum_mono(synth_hihat(open_hat=is_open, velocity=hv, rng=tb.rng),
                             t0 + s * tb.step16_sec, pan=0.25 if s % 2 else -0.20)

        # Cyber glitch stutters every 4 bars
        if bar % 4 == 3:
            gl, gr = synth_glitch_burst(0.16, base_freq=880.0, velocity=0.28, rng=tb.rng)
            tb.add_music(gl, gr, t0 + 3.25 * tb.beat_sec)
            tb.apply_glitch_stutter(t0 + 3.5 * tb.beat_sec, tb.step16_sec * 0.5, 4, bitcrush=5)

    tb.render_ogg(out_path, sidechain_depth=0.58, reverb_wet=0.22)


# =============================================================================
# TRACK 3: VOID COMBAT ("CRIMSON CIRCUIT" — 138 BPM, E HARMONIC/PHRYGIAN, 32 BARS)
# =============================================================================

def build_void_combat_theme(out_path: str) -> None:
    tb = TrackBuilder(bpm=138.0, bars=32, seed=33)
    roots = ['E1', 'E1', 'F1', 'E1', 'C2', 'B1', 'G1', 'F1']
    chords = [
        ['E3', 'G3', 'B3', 'F4'],
        ['F3', 'A3', 'C4', 'E4'],
        ['C3', 'E3', 'G3', 'B3'],
        ['B2', 'D#3', 'F#3', 'A3'],
    ]

    for bar in range(32):
        t0 = bar * tb.bar_sec
        rf = note_freq(roots[bar % 8])
        if bar % 8 == 4:
            bl, br = synth_reese_bass(rf, tb.bar_sec * 2.0, 220.0, 680.0, drive=2.6, velocity=0.68)
            tb.add_bass(bl, br, t0)
        else:
            for s in range(16):
                if s in (0, 2, 3, 4, 6, 8, 10, 11, 12, 14, 15):
                    oct_mult = 2.0 if s in (3, 11, 15) else 1.0
                    b = synth_acid_bass(rf * oct_mult, tb.step16_sec * 1.1, accent=(s in (3, 11)), drive=3.0, velocity=0.72)
                    tb.add_bass(b, b, t0 + s * tb.step16_sec)

        if bar % 2 == 0:
            pl, pr = synth_dark_pad(chords[(bar // 2) % 4], 2.0 * tb.bar_sec, cutoff_hz=1200.0, velocity=0.35)
            tb.add_music(pl, pr, t0)

    # Aggressive Japanese harmonic minor shamisen slashes
    scale = ['E4', 'F4', 'G#4', 'A4', 'B4', 'C5', 'D#5', 'E5']
    for bar in range(32):
        t0 = bar * tb.bar_sec
        for s in [0, 3, 6, 8, 10, 12, 14]:
            idx = (bar * 2 + s) % len(scale)
            sham = synth_cyber_shamisen(
                note_freq(scale[idx]), 0.48, velocity=0.52, bend_semitones=1.0 if s == 12 else 0.0,
                brightness=0.95, rng=tb.rng
            )
            tb.add_music_mono(sham, t0 + s * tb.step16_sec, pan=-0.4 if s % 4 == 0 else 0.4)

    # Dark urgent synth lead (bars 8..15, 24..31)
    lead_seq = [
        (0.0, 'E5', 0.7), (0.75, 'F5', 0.7), (1.5, 'G#5', 1.0), (2.5, 'B5', 0.9),
        (3.5, 'C6', 0.5), (4.0, 'B5', 1.2), (5.5, 'G#5', 0.8), (6.5, 'F5', 1.4),
    ]
    for bar_s in [8, 12, 24, 28]:
        t0 = bar_s * tb.bar_sec
        for b_off, n_name, b_dur in lead_seq:
            ll, lr = synth_cyber_lead(note_freq(n_name), b_dur * tb.beat_sec, velocity=0.36)
            tb.add_music(ll, lr, t0 + b_off * tb.beat_sec)

    # Breakbeat / four-on-floor alternating cyber percussion
    for bar in range(32):
        t0 = bar * tb.bar_sec
        if 16 <= bar <= 19:
            for s in [0, 6, 10]:
                tb.add_drum_mono(synth_kick(0.32, 1.0, 0.86), t0 + s * tb.step16_sec, is_kick=True)
            for s in [4, 12]:
                tb.add_drum_mono(synth_snare(0.24, 0.74, tb.rng), t0 + s * tb.step16_sec)
        else:
            for s in [0, 4, 8, 12] + ([6, 14] if bar % 4 == 3 else []):
                tb.add_drum_mono(synth_kick(0.30, 1.05, 0.90), t0 + s * tb.step16_sec, is_kick=True)
            for s, v in [(4, 0.80), (12, 0.84), (15, 0.38)]:
                tb.add_drum_mono(synth_snare(0.21, v, tb.rng), t0 + s * tb.step16_sec)
        for s in range(16):
            tb.add_drum_mono(synth_hihat(open_hat=(s in (6, 14)), velocity=0.28 if s % 2 == 0 else 0.14, rng=tb.rng),
                             t0 + s * tb.step16_sec, pan=-0.25 if s % 2 else 0.25)
        if bar % 4 == 3:
            gl, gr = synth_glitch_burst(0.14, base_freq=1040.0, velocity=0.30, rng=tb.rng)
            tb.add_music(gl, gr, t0 + 3.0 * tb.beat_sec)
            tb.apply_glitch_stutter(t0 + 3.5 * tb.beat_sec, tb.step16_sec * 0.5, 4, bitcrush=4)

    tb.render_ogg(out_path, sidechain_depth=0.60, reverb_wet=0.22)


# =============================================================================
# TRACK 4: BOSS SHOWDOWN ("SOVEREIGN OF FRACTURES" — 150 BPM, C PHRYGIAN DOM, 32 BARS)
# =============================================================================

def build_boss_theme(out_path: str) -> None:
    tb = TrackBuilder(bpm=150.0, bars=32, seed=44)
    roots = ['C1', 'C1', 'Db1', 'C1', 'Ab1', 'G1', 'F1', 'G1']
    chords = [
        ['C3', 'E3', 'G3', 'Db4'],
        ['Db3', 'F3', 'Ab3', 'C4'],
        ['Ab2', 'C3', 'Eb3', 'G3'],
        ['G2', 'B2', 'D3', 'F3'],
    ]

    # Towering Braaam impacts + snarling Reese/Acid bass
    for bar in range(32):
        t0 = bar * tb.bar_sec
        rf = note_freq(roots[bar % 8])
        if bar % 4 == 0:
            brl, brr = synth_braaam(rf * 2.0, 2.1, velocity=0.62)
            tb.add_music(brl, brr, t0)
        if bar % 2 == 0:
            pl, pr = synth_dark_pad(chords[(bar // 2) % 4], 2.0 * tb.bar_sec, cutoff_hz=1450.0, velocity=0.36)
            tb.add_music(pl, pr, t0)

        # Relentless 16th bass with heavy octave jumps
        for s in range(16):
            if bar in (16, 17) and s >= 8:
                continue
            if s % 2 == 0 or s in (3, 7, 11, 15):
                mult = 2.0 if s in (3, 6, 11, 14) else 1.0
                b = synth_acid_bass(rf * mult, tb.step16_sec * 1.15, accent=(s % 4 == 3), drive=3.2, velocity=0.74)
                tb.add_bass(b, b, t0 + s * tb.step16_sec)

    # Frantic Phrygian Dominant shamisen & screaming cyber lead
    boss_scale = ['C5', 'Db5', 'E5', 'F5', 'G5', 'Ab5', 'Bb5', 'C6']
    for bar in range(32):
        t0 = bar * tb.bar_sec
        for s in [0, 2, 4, 6, 8, 10, 12, 14]:
            if 16 <= bar <= 19 and s >= 8:
                continue
            n_name = boss_scale[(s // 2 + bar * 3) % len(boss_scale)]
            sham = synth_cyber_shamisen(
                note_freq(n_name), 0.42, velocity=0.46, bend_semitones=-1.0 if s == 12 else 0.0,
                brightness=0.96, rng=tb.rng
            )
            tb.add_music_mono(sham, t0 + s * tb.step16_sec, pan=-0.45 if s % 4 == 0 else 0.45)

    boss_lead = [
        (0.0, 'C5', 0.8), (1.0, 'Db5', 0.7), (1.5, 'E5', 1.1), (2.75, 'G5', 1.1),
        (4.0, 'Ab5', 1.2), (5.5, 'G5', 0.8), (6.5, 'E5', 0.7), (7.25, 'Db5', 0.7),
    ]
    for bar_s in [4, 8, 12, 20, 24, 28]:
        t0 = bar_s * tb.bar_sec
        for b_off, n_name, b_dur in boss_lead:
            ll, lr = synth_cyber_lead(note_freq(n_name), b_dur * tb.beat_sec, velocity=0.40)
            tb.add_music(ll, lr, t0 + b_off * tb.beat_sec)

    # Fast DnB / industrial Amen-inspired cyber breakbeat
    for bar in range(32):
        t0 = bar * tb.bar_sec
        if bar in (16, 17):
            tb.add_drum_mono(synth_taiko(1.1, velocity=0.85), t0, is_kick=True)
            gl, gr = synth_glitch_burst(0.22, base_freq=1220.0, velocity=0.35, rng=tb.rng)
            tb.add_music(gl, gr, t0 + 2.0 * tb.beat_sec)
            tb.apply_glitch_stutter(t0 + 2.5 * tb.beat_sec, tb.step16_sec * 0.5, 6, bitcrush=4)
            continue

        # Syncopated breakbeat kick + double-kick fills
        kicks = [0, 6, 10] if bar % 2 == 0 else [0, 3, 10, 14]
        for s in kicks:
            tb.add_drum_mono(synth_kick(0.28, punch=1.15, velocity=0.92), t0 + s * tb.step16_sec, is_kick=True)

        # Snare backbeat + Amen ghost snares
        for s, v in [(4, 0.86), (7, 0.35), (9, 0.38), (12, 0.88)]:
            tb.add_drum_mono(synth_snare(0.20, velocity=v, rng=tb.rng), t0 + s * tb.step16_sec)

        if bar % 4 == 3:
            # Rapid snare/tom turnaround fill
            for s in [13, 14, 15]:
                tb.add_drum_mono(synth_snare(0.15, velocity=0.68, rng=tb.rng), t0 + s * tb.step16_sec)
            tb.apply_glitch_stutter(t0 + 3.5 * tb.beat_sec, tb.step16_sec * 0.35, 6, bitcrush=4)

        for s in range(16):
            tb.add_drum_mono(synth_hihat(open_hat=(s in (2, 10)), velocity=0.30 if s % 2 == 0 else 0.16, rng=tb.rng),
                             t0 + s * tb.step16_sec, pan=0.3 if s % 2 else -0.3)

    tb.render_ogg(out_path, sidechain_depth=0.62, reverb_wet=0.20)


def main() -> None:
    os.makedirs(OUTPUT_DIR, exist_ok=True)
    print(f"Generating Shadow Rift dark glitch cyber-ninja soundtrack into: {OUTPUT_DIR}")
    build_menu_theme(os.path.join(OUTPUT_DIR, "menu_theme.ogg"))
    build_combat_theme(os.path.join(OUTPUT_DIR, "combat_theme.ogg"))
    build_void_combat_theme(os.path.join(OUTPUT_DIR, "void_combat_theme.ogg"))
    build_boss_theme(os.path.join(OUTPUT_DIR, "boss_theme.ogg"))
    print("All 4 seamless Ogg Vorbis tracks generated successfully!")


if __name__ == "__main__":
    main()
