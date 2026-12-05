"""
Generates 2 additional distinct looping cyber-ninja combat music tracks for Shadow Rift
using NumPy, SciPy, and FFmpeg so players can audition multiple soundtrack vibes in Settings:
  1. ronin_shamisen_theme.ogg  ("Ronin Shamisen Protocol" — 126 BPM, A Hirajoshi / Minor Pentatonic)
  2. breakcore_overdrive_theme.ogg ("Breakcore Overdrive"    — 160 BPM, D Minor fast cyber breakbeats)
"""

from __future__ import annotations

import math
import os
import subprocess
import numpy as np
import scipy.signal as signal
import scipy.io.wavfile as wavfile

SR = 44100
TAU = math.pi * 2.0
OUT_DIR = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "audio", "music")


def note_freq(midi: int) -> float:
    return 440.0 * (2.0 ** ((midi - 69) / 12.0))


def b_lowpass(audio: np.ndarray, fc: float) -> np.ndarray:
    sos = signal.butter(2, max(0.002, min(0.92, fc / (SR * 0.5))), btype="low", output="sos")
    return signal.sosfilt(sos, audio)


def b_bandpass(audio: np.ndarray, f0: float, f1: float) -> np.ndarray:
    nyq = SR * 0.5
    sos = signal.butter(2, [max(0.002, f0 / nyq), min(0.92, f1 / nyq)], btype="band", output="sos")
    return signal.sosfilt(sos, audio)


def add_stereo(mix_l: np.ndarray, mix_r: np.ndarray, mono: np.ndarray, start_s: int, pan: float = 0.0, gain: float = 1.0) -> None:
    total = len(mix_l)
    if start_s >= total or len(mono) == 0:
        return
    ang = (max(-1.0, min(1.0, pan)) + 1.0) * (math.pi * 0.25)
    l_g = gain * math.cos(ang)
    r_g = gain * math.sin(ang)
    end_s = min(total, start_s + len(mono))
    chunk = mono[: end_s - start_s]
    mix_l[start_s:end_s] += chunk * l_g
    mix_r[start_s:end_s] += chunk * r_g


def synth_kick(dur: float = 0.22, f0: float = 155.0, f1: float = 42.0) -> np.ndarray:
    t = np.linspace(0.0, dur, int(dur * SR), endpoint=False)
    k = math.log(f1 / f0) / 0.075
    freq = np.where(t < 0.075, f0 * np.exp(k * t), f1)
    phase = np.cumsum(freq) * (TAU / SR)
    click = np.exp(-t * 180.0) * 0.45
    return np.tanh((np.sin(phase) * np.exp(-t * 14.0) + click) * 1.45)


def synth_snare(rng: np.random.Generator, dur: float = 0.18) -> np.ndarray:
    t = np.linspace(0.0, dur, int(dur * SR), endpoint=False)
    body = np.sin(TAU * (195.0 - 95.0 * t) * t) * np.exp(-t * 24.0) * 0.65
    snap = b_bandpass(rng.uniform(-1.0, 1.0, len(t)), 1100.0, 6800.0) * np.exp(-t * 19.0) * 0.85
    return np.tanh((body + snap) * 1.35)


def synth_hat(rng: np.random.Generator, dur: float = 0.06, open_hat: bool = False) -> np.ndarray:
    t = np.linspace(0.0, dur, int(dur * SR), endpoint=False)
    dec = 18.0 if open_hat else 62.0
    nz = b_bandpass(rng.uniform(-1.0, 1.0, len(t)), 5400.0, 13000.0)
    return nz * np.exp(-t * dec) * 0.48


def synth_shamisen(midi: int, dur: float = 0.42) -> np.ndarray:
    f = note_freq(midi)
    t = np.linspace(0.0, dur, int(dur * SR), endpoint=False)
    # Sharp bachi plectrum snap + bright Karplus-style harmonic decay
    body = np.zeros_like(t)
    for k in range(1, 9):
        if k * f > SR * 0.42:
            break
        decay = 7.5 + k * 2.2
        body += (1.0 / (k ** 0.85)) * np.sin(TAU * f * k * t + k * 0.4) * np.exp(-t * decay)
    pluck_click = np.sin(TAU * f * 3.1 * t) * np.exp(-t * 95.0) * 0.45
    return np.tanh((body * 0.42 + pluck_click) * 1.35)


def synth_acid_bass(midi: int, dur: float = 0.18, cutoff: float = 850.0) -> np.ndarray:
    f = note_freq(midi)
    t = np.linspace(0.0, dur, int(dur * SR), endpoint=False)
    phase = (t * f) % 1.0
    saw = 2.0 * phase - 1.0
    sub = np.sin(TAU * f * 0.5 * t) * 0.65
    sig = b_lowpass(saw * 0.7 + sub, cutoff) * np.exp(-t * 9.5)
    return np.tanh(sig * 1.55)


def render_ogg(filename: str, left: np.ndarray, right: np.ndarray) -> None:
    os.makedirs(OUT_DIR, exist_ok=True)
    peak = max(float(np.max(np.abs(left))), float(np.max(np.abs(right))), 1e-5)
    scale = 0.84 / peak
    stereo = np.stack([np.clip(left * scale, -1.0, 1.0), np.clip(right * scale, -1.0, 1.0)], axis=1)
    pcm = (stereo * 32767.0).astype(np.int16)

    wav_tmp = os.path.join(OUT_DIR, f"_tmp_{filename}.wav")
    ogg_out = os.path.join(OUT_DIR, filename)
    wavfile.write(wav_tmp, SR, pcm)
    subprocess.run(
        ["ffmpeg", "-y", "-i", wav_tmp, "-c:a", "libvorbis", "-q:a", "6", ogg_out],
        check=True,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )
    os.remove(wav_tmp)
    print("Generated", ogg_out)


def generate_ronin_shamisen() -> None:
    # 126 BPM, 16 bars, A Hirajoshi [A3=57, B3=59, C4=60, E4=64, F4=65, A4=69, B4=71, C5=72, E5=76, F5=77]
    rng = np.random.default_rng(101)
    bpm = 126.0
    step_sec = 60.0 / bpm / 4.0  # 16th note
    bars = 16
    steps = bars * 16
    total_s = int(steps * step_sec * SR)
    l = np.zeros(total_s, dtype=np.float64)
    r = np.zeros(total_s, dtype=np.float64)

    kick = synth_kick(0.24, 150.0, 41.0)
    snare = synth_snare(rng, 0.19)
    hat_c = synth_hat(rng, 0.055, False)
    hat_o = synth_hat(rng, 0.14, True)

    scale = [57, 59, 60, 64, 65, 69, 71, 72, 76, 77]
    bass_roots = [33, 33, 36, 35, 33, 33, 36, 38]  # A1, C2, B1, D2
    riff = [
        0, -1, 3, -1, 4, 3, 2, -1,
        5, -1, 4, 3, 2, 1, 0, -1,
        0, 3, 5, -1, 7, 6, 5, 4,
        5, -1, 4, 2, 3, 1, 0, -1,
    ]

    for s in range(steps):
        pos = int(s * step_sec * SR)
        bar = s // 16
        bstep = s % 16

        # Taiko/Cyber trap groove
        if bstep in (0, 6, 10) or (bar % 2 == 1 and bstep == 14):
            add_stereo(l, r, kick, pos, 0.0, 0.92)
        if bstep in (4, 12):
            add_stereo(l, r, snare, pos, 0.04, 0.76)
        if bstep % 2 == 0 or (bar >= 8 and bstep in (3, 7, 11, 15)):
            add_stereo(l, r, hat_o if bstep == 14 else hat_c, pos, -0.25 if (bstep % 4 == 0) else 0.25, 0.45)

        # Sub pulse bass
        if bstep in (0, 3, 6, 8, 10, 14):
            root = bass_roots[(bar // 2) % len(bass_roots)]
            add_stereo(l, r, synth_acid_bass(root, step_sec * 1.4, 420.0 + (bar % 4) * 90.0), pos, 0.0, 0.68)

        # Cyber Shamisen lead
        r_idx = riff[s % len(riff)]
        if r_idx >= 0:
            midi = scale[r_idx % len(scale)] + (12 if bar >= 8 and bstep % 4 == 0 else 0)
            pan = -0.35 if (s % 2 == 0) else 0.35
            add_stereo(l, r, synth_shamisen(midi, 0.44), pos, pan, 0.62)

    render_ogg("ronin_shamisen_theme.ogg", l, r)


def generate_breakcore_overdrive() -> None:
    # 160 BPM, 16 bars, frantic cyber-breakbeats + acid arps
    rng = np.random.default_rng(202)
    bpm = 160.0
    step_sec = 60.0 / bpm / 4.0
    bars = 16
    steps = bars * 16
    total_s = int(steps * step_sec * SR)
    l = np.zeros(total_s, dtype=np.float64)
    r = np.zeros(total_s, dtype=np.float64)

    kick = synth_kick(0.18, 175.0, 44.0)
    snare = synth_snare(rng, 0.14)
    hat_c = synth_hat(rng, 0.045, False)

    arp_notes = [50, 57, 62, 65, 69, 65, 62, 57, 50, 58, 62, 67, 70, 67, 62, 58]  # D minor / Bb hex
    for s in range(steps):
        pos = int(s * step_sec * SR)
        bar = s // 16
        bstep = s % 16

        # Choppy breakbeat pattern with micro-stutters on bar 4/8/12/16
        is_fill = (bar % 4 == 3 and bstep >= 12)
        if bstep in (0, 3, 10) or (is_fill and bstep in (12, 14)):
            add_stereo(l, r, kick, pos, 0.0, 0.88)
        if bstep in (4, 9, 12) or (is_fill and bstep in (13, 15)):
            add_stereo(l, r, snare, pos, 0.12 if (bstep % 2) else -0.12, 0.72)
        add_stereo(l, r, hat_c, pos, -0.35 if (bstep % 2 == 0) else 0.35, 0.38 if not is_fill else 0.55)

        # Rolling acid synth bassline every step
        bass_m = 38 if (bar % 4 < 2) else (34 if bar % 4 == 2 else 36)
        if bstep % 2 == 0:
            cutoff = 600.0 + 700.0 * (0.5 + 0.5 * math.sin(s * 0.19))
            add_stereo(l, r, synth_acid_bass(bass_m, step_sec * 1.25, cutoff), pos, 0.0, 0.58)

        # High cyber arp
        lead_m = arp_notes[s % len(arp_notes)] + (12 if bar >= 8 else 0)
        pan = math.sin(s * 0.45) * 0.55
        add_stereo(l, r, synth_acid_bass(lead_m, step_sec * 1.1, 1850.0), pos, pan, 0.36)

    render_ogg("breakcore_overdrive_theme.ogg", l, r)


if __name__ == "__main__":
    generate_ronin_shamisen()
    generate_breakcore_overdrive()
