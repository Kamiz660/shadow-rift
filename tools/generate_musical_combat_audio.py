"""
Generates warm, non-cyber acoustic/cinematic instrument samples & a spacious A-Minor
("Am -> F -> C -> G") Reactive Score backing loop for Shadow Rift's Procedural
Musical Combat System using NumPy, SciPy, and FFmpeg.

Outputs:
  assets/audio/music_sfx/pluck_koto_C3.wav, C4, C5    (Karplus-Strong woody silk pluck)
  assets/audio/music_sfx/warm_keys_C3.wav, C4, C5     (Velvet bell-tine Rhodes/celesta)
  assets/audio/music_sfx/cello_bass_C2.wav, C3        (Deep acoustic bass/cello pizzicato)
  assets/audio/music/reactive_score_theme.ogg         (124 BPM, Am -> F -> C -> G, 16 bars loop)
"""

from __future__ import annotations

import math
import os
import subprocess
import wave
import numpy as np
import scipy.signal as signal
import scipy.io.wavfile as wavfile

SR = 44100
TAU = math.pi * 2.0
BASE_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SFX_OUT = os.path.join(BASE_DIR, "assets", "audio", "music_sfx")
MUSIC_OUT = os.path.join(BASE_DIR, "assets", "audio", "music")


def midi_to_freq(midi: int) -> float:
    return 440.0 * (2.0 ** ((midi - 69) / 12.0))


def write_wav(path: str, audio: np.ndarray) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    peak = float(np.max(np.abs(audio))) if len(audio) > 0 else 1.0
    if peak > 1e-6:
        audio = audio * (0.88 / peak)
    pcm = (np.clip(audio, -1.0, 1.0) * 32767.0).astype(np.int16)
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm.tobytes())


def lowpass(audio: np.ndarray, fc: float, order: int = 2) -> np.ndarray:
    sos = signal.butter(order, max(0.002, min(0.92, fc / (SR * 0.5))), btype="low", output="sos")
    return signal.sosfilt(sos, audio)


def bandpass(audio: np.ndarray, f0: float, f1: float) -> np.ndarray:
    nyq = SR * 0.5
    sos = signal.butter(2, [max(0.002, f0 / nyq), min(0.92, f1 / nyq)], btype="band", output="sos")
    return signal.sosfilt(sos, audio)


def synth_koto_pluck(midi: int, dur: float = 0.65, seed: int = 11) -> np.ndarray:
    """Natural Karplus-Strong plucked string with woody body resonance (zero sci-fi zap)."""
    rng = np.random.default_rng(seed + midi)
    freq = midi_to_freq(midi)
    n = int(dur * SR)
    delay = max(2, int(round(SR / freq)))
    # Filtered warm burst excitation
    exc = lowpass(rng.uniform(-1.0, 1.0, delay), min(4200.0, freq * 6.5))
    buf = np.zeros(n + delay, dtype=np.float64)
    buf[:delay] = exc
    damp = 0.994 - min(0.012, freq / 90000.0)
    for i in range(delay, n + delay):
        # 2-point averaging filter mimics natural string absorption
        buf[i] = damp * 0.5 * (buf[i - delay] + buf[i - delay + 1 if (i - delay + 1) < i else i - delay])
    out = buf[delay:delay + n]
    t = np.linspace(0.0, dur, n, endpoint=False)
    body = out + lowpass(out, 420.0) * 0.35
    env = np.minimum(1.0, t / 0.004) * np.exp(-t * 3.8)
    fade_out = np.ones(n)
    tail = min(n, int(0.04 * SR))
    fade_out[-tail:] = np.linspace(1.0, 0.0, tail)
    return body * env * fade_out


def synth_warm_keys(midi: int, dur: float = 0.95) -> np.ndarray:
    """Warm velvet electric-piano / celesta bell tone for lush chords & flourishes."""
    f = midi_to_freq(midi)
    n = int(dur * SR)
    t = np.linspace(0.0, dur, n, endpoint=False)
    fundamental = np.sin(TAU * f * t) * np.exp(-t * 2.6)
    warm_2 = 0.36 * np.sin(TAU * (f * 2.0) * t) * np.exp(-t * 4.5)
    tine_bell = 0.18 * np.sin(TAU * (f * 3.0) * t) * np.exp(-t * 11.0)
    shimmer = 0.07 * np.sin(TAU * (f * 4.0) * t) * np.exp(-t * 18.0)
    attack = np.minimum(1.0, t / 0.007)
    fade_out = np.ones(n)
    tail = min(n, int(0.06 * SR))
    fade_out[-tail:] = np.linspace(1.0, 0.0, tail)
    return np.tanh((fundamental + warm_2 + tine_bell + shimmer) * attack * 1.15) * fade_out


def synth_cello_pizz(midi: int, dur: float = 0.58) -> np.ndarray:
    """Deep warm wooden acoustic bass / cello pizzicato punch."""
    f = midi_to_freq(midi)
    n = int(dur * SR)
    t = np.linspace(0.0, dur, n, endpoint=False)
    sig = (
        np.sin(TAU * f * t) * 0.85 * np.exp(-t * 4.5)
        + np.sin(TAU * (f * 2.0) * t) * 0.42 * np.exp(-t * 7.2)
        + np.sin(TAU * (f * 3.0) * t) * 0.16 * np.exp(-t * 12.0)
    )
    wood_knock = lowpass(np.sin(TAU * 115.0 * t) * np.exp(-t * 42.0), 350.0) * 0.35
    attack = np.minimum(1.0, t / 0.005)
    fade_out = np.ones(n)
    tail = min(n, int(0.04 * SR))
    fade_out[-tail:] = np.linspace(1.0, 0.0, tail)
    return np.tanh((sig + wood_knock) * attack * 1.3) * fade_out


def synth_taiko_soft(dur: float = 0.28) -> np.ndarray:
    n = int(dur * SR)
    t = np.linspace(0.0, dur, n, endpoint=False)
    k = math.log(48.0 / 128.0) / 0.09
    freq = np.where(t < 0.09, 128.0 * np.exp(k * t), 48.0)
    phase = np.cumsum(freq) * (TAU / SR)
    return np.tanh(np.sin(phase) * np.exp(-t * 11.5) * 1.3)


def generate_reactive_score_loop() -> None:
    """124 BPM, 16 bars, A Minor (Am -> F -> C -> G) warm spacious backing track."""
    rng = np.random.default_rng(707)
    bpm = 124.0
    step_sec = 60.0 / bpm / 4.0  # 16th note
    bars = 16
    steps = bars * 16
    total_s = int(steps * step_sec * SR)
    left = np.zeros(total_s, dtype=np.float64)
    right = np.zeros(total_s, dtype=np.float64)

    taiko = synth_taiko_soft()
    chords = [
        # Root MIDI + warm mid pad triads (kept soft & low so combat plucks own upper range)
        (45, [57, 60, 64]),  # Am (A2, C4, E4)
        (41, [53, 57, 60]),  # F  (F2, A3, C4)
        (48, [60, 64, 67]),  # C  (C3, E4, G4)
        (43, [55, 59, 62]),  # G  (G2, B3, D4)
    ]

    def add_mix(mono: np.ndarray, start_s: int, pan: float = 0.0, gain: float = 1.0) -> None:
        if start_s >= total_s or len(mono) == 0:
            return
        ang = (max(-1.0, min(1.0, pan)) + 1.0) * (math.pi * 0.25)
        end_s = min(total_s, start_s + len(mono))
        chunk = mono[:end_s - start_s] * gain
        left[start_s:end_s] += chunk * math.cos(ang)
        right[start_s:end_s] += chunk * math.sin(ang)

    shaker_nz = bandpass(rng.uniform(-1.0, 1.0, int(0.045 * SR)), 3200.0, 7800.0)
    shaker_t = np.linspace(0.0, 0.045, len(shaker_nz), endpoint=False)
    shaker = shaker_nz * np.exp(-shaker_t * 58.0) * 0.25

    for bar in range(bars):
        root_m, triad = chords[bar % 4]
        bar_start = int(bar * 16 * step_sec * SR)

        # Soft warm pad chord per bar (gentle attack & release)
        pad_dur = 16 * step_sec
        pn = min(total_s - bar_start, int(pad_dur * SR))
        pt = np.linspace(0.0, pad_dur, pn, endpoint=False)
        pad = np.zeros(pn, dtype=np.float64)
        for idx, tm in enumerate(triad):
            f = midi_to_freq(tm)
            pad += (np.sin(TAU * f * pt) * 0.65 + np.sin(TAU * f * 1.003 * pt) * 0.35) * (0.28 if idx == 0 else 0.22)
        pad_env = np.minimum(1.0, pt / 0.18) * np.minimum(1.0, (pad_dur - pt) / 0.22)
        pad = lowpass(pad * np.maximum(0.0, pad_env), 920.0)
        add_mix(pad, bar_start, -0.15 if (bar % 2 == 0) else 0.15, 0.55)

        # Subtle rhythmic groove: warm taiko pulse + soft shaker + root bass pizzicato
        for bstep in range(16):
            pos = int((bar * 16 + bstep) * step_sec * SR)
            if bstep in (0, 6, 10):
                add_mix(taiko, pos, 0.0, 0.72 if bstep == 0 else 0.48)
            if bstep in (0, 8, 12):
                add_mix(synth_cello_pizz(root_m - 12 if bstep == 0 else root_m, 0.42), pos, 0.0, 0.62 if bstep == 0 else 0.42)
            if bstep % 2 == 1:
                add_mix(shaker, pos, -0.25 if (bstep % 4 == 1) else 0.25, 0.35)

    os.makedirs(MUSIC_OUT, exist_ok=True)
    peak = max(float(np.max(np.abs(left))), float(np.max(np.abs(right))), 1e-5)
    scale = 0.72 / peak  # Intentional headroom for combat musical instruments on top
    stereo = np.stack([np.clip(left * scale, -1.0, 1.0), np.clip(right * scale, -1.0, 1.0)], axis=1)
    pcm = (stereo * 32767.0).astype(np.int16)

    wav_tmp = os.path.join(MUSIC_OUT, "_tmp_reactive.wav")
    ogg_out = os.path.join(MUSIC_OUT, "reactive_score_theme.ogg")
    wavfile.write(wav_tmp, SR, pcm)
    subprocess.run(
        ["ffmpeg", "-y", "-i", wav_tmp, "-c:a", "libvorbis", "-q:a", "6", ogg_out],
        check=True,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )
    os.remove(wav_tmp)
    print("Generated", ogg_out)


def main() -> None:
    write_wav(os.path.join(SFX_OUT, "pluck_koto_C3.wav"), synth_koto_pluck(48))
    write_wav(os.path.join(SFX_OUT, "pluck_koto_C4.wav"), synth_koto_pluck(60))
    write_wav(os.path.join(SFX_OUT, "pluck_koto_C5.wav"), synth_koto_pluck(72))

    write_wav(os.path.join(SFX_OUT, "warm_keys_C3.wav"), synth_warm_keys(48))
    write_wav(os.path.join(SFX_OUT, "warm_keys_C4.wav"), synth_warm_keys(60))
    write_wav(os.path.join(SFX_OUT, "warm_keys_C5.wav"), synth_warm_keys(72))

    write_wav(os.path.join(SFX_OUT, "cello_bass_C2.wav"), synth_cello_pizz(36))
    write_wav(os.path.join(SFX_OUT, "cello_bass_C3.wav"), synth_cello_pizz(48))

    generate_reactive_score_loop()
    print("Generated 8 warm musical instrument WAVs and reactive_score_theme.ogg")


if __name__ == "__main__":
    main()
