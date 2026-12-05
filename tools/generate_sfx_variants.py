"""
Procedural NumPy/SciPy attack SFX variant generator for Shadow Rift.
Generates Cyber Pulse (_cyber) and Heavy Rail (_rail) WAV alternatives for each
independently selectable attack audio slot in Settings:
  - Rifle Shot:   attack_throw_cyber.wav, attack_throw_rail.wav
  - Melee Slash:  stab_hit_cyber.wav, backstab_crit_cyber.wav,
                  stab_hit_rail.wav, backstab_crit_rail.wav
  - Rift Dagger:  rift_throw_cyber.wav, rift_blink_cyber.wav, rift_spin_cyber.wav,
                  rift_throw_rail.wav, rift_blink_rail.wav, rift_spin_rail.wav
  - Shadow Dash:  dash_cyber.wav, dash_reset_cyber.wav, dash_empower_cyber.wav,
                  dash_rail.wav, dash_reset_rail.wav, dash_empower_rail.wav
"""

from __future__ import annotations

import math
import os
import wave
import numpy as np
import scipy.signal as signal

SR = 44100
TAU = math.pi * 2.0
BASE_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SFX_DIR = os.path.join(BASE_DIR, "assets", "audio", "sfx")


def write_wav(name: str, audio: np.ndarray) -> None:
    path = os.path.join(SFX_DIR, f"{name}.wav")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    peak = float(np.max(np.abs(audio))) if len(audio) > 0 else 1.0
    if peak > 1e-5:
        audio = audio * (0.88 / max(0.88, peak))
    pcm = np.clip(audio, -1.0, 1.0)
    pcm16 = (pcm * 32767.0).astype(np.int16)
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm16.tobytes())


def butter(audio: np.ndarray, cutoff: float | tuple[float, float], btype: str = "low", order: int = 3) -> np.ndarray:
    nyq = SR * 0.5
    if isinstance(cutoff, tuple):
        norm = [max(0.001, min(0.95, c / nyq)) for c in cutoff]
    else:
        norm = max(0.001, min(0.95, cutoff / nyq))
    sos = signal.butter(order, norm, btype=btype, output="sos")
    return signal.sosfilt(sos, audio)


def exp_sweep(dur: float, f0: float, f1: float) -> np.ndarray:
    t = np.linspace(0.0, dur, int(dur * SR), endpoint=False)
    k = math.log(max(1.0, f1) / max(1.0, f0)) / max(1e-4, dur)
    phase = TAU * f0 * (np.exp(k * t) - 1.0) / k
    return np.sin(phase)


def main() -> None:
    rng = np.random.default_rng(2026)

    # 1A. Rifle Shot - Cyber Pulse (tight synth-laser snap + punchy sub transient)
    t = np.linspace(0.0, 0.22, int(0.22 * SR), endpoint=False)
    zap = exp_sweep(0.22, 1950.0, 145.0) * np.exp(-t * 20.0)
    harm = np.sign(exp_sweep(0.22, 3100.0, 260.0)) * 0.30 * np.exp(-t * 28.0)
    transient = butter(rng.uniform(-1.0, 1.0, len(t)), (900.0, 5200.0), "band") * np.exp(-t * 48.0) * 0.65
    write_wav("attack_throw_cyber", np.tanh((zap * 0.9 + harm + transient) * 1.5))

    # 1B. Rifle Shot - Heavy Rail (coilgun thunder + mechanical bolt lock)
    t = np.linspace(0.0, 0.28, int(0.28 * SR), endpoint=False)
    punch = exp_sweep(0.28, 320.0, 52.0) * np.exp(-t * 14.0) * 1.1
    crack = butter(rng.uniform(-1.0, 1.0, len(t)), 2400.0, "high") * np.exp(-t * 36.0) * 0.75
    metal = np.sin(TAU * 4200.0 * t) * np.exp(-t * 42.0) * 0.28
    write_wav("attack_throw_rail", np.tanh((punch + crack + metal) * 1.8))

    # 2A. Melee Slash & Backstab - Cyber Pulse (crystalline blade + fifth bell)
    t = np.linspace(0.0, 0.26, int(0.26 * SR), endpoint=False)
    slice_nz = butter(rng.uniform(-1.0, 1.0, len(t)), (1400.0, 6800.0), "band") * np.exp(-t * 22.0)
    edge = np.sin(TAU * (1320.0 - 480.0 * t) * t) * np.exp(-t * 18.0) * 0.45
    thump = exp_sweep(0.26, 220.0, 68.0) * np.exp(-t * 24.0) * 0.75
    write_wav("stab_hit_cyber", np.tanh((slice_nz * 0.75 + edge + thump) * 1.4))

    tc = np.linspace(0.0, 0.42, int(0.42 * SR), endpoint=False)
    bell = (np.sin(TAU * 880.0 * tc) + 0.6 * np.sin(TAU * 1320.0 * tc) + 0.4 * np.sin(TAU * 1760.0 * tc)) * np.exp(-tc * 9.5)
    crit_sub = exp_sweep(0.42, 260.0, 48.0) * np.exp(-tc * 11.0) * 0.95
    crit_air = butter(rng.uniform(-1.0, 1.0, len(tc)), (1800.0, 7500.0), "band") * np.exp(-tc * 16.0) * 0.55
    write_wav("backstab_crit_cyber", np.tanh((bell * 0.55 + crit_sub + crit_air) * 1.5))

    # 2B. Melee Slash & Backstab - Heavy Rail (industrial anvil saw + deep sub slam)
    t = np.linspace(0.0, 0.30, int(0.30 * SR), endpoint=False)
    anvil = (np.sin(TAU * 412.0 * t) + 0.7 * np.sin(TAU * 689.0 * t) + 0.45 * np.sin(TAU * 1120.0 * t)) * np.exp(-t * 15.0)
    grind = butter(rng.uniform(-1.0, 1.0, len(t)), 1900.0, "low") * np.exp(-t * 19.0) * 0.85
    write_wav("stab_hit_rail", np.tanh((anvil * 0.7 + grind + exp_sweep(0.30, 180.0, 44.0) * np.exp(-t * 16.0)) * 1.9))

    bell_r = (np.sin(TAU * 520.0 * tc) + 0.8 * np.sin(TAU * 782.0 * tc) + 0.5 * np.sin(TAU * 1560.0 * tc)) * np.exp(-tc * 8.0)
    slam_r = exp_sweep(0.42, 210.0, 38.0) * np.exp(-tc * 8.5) * 1.2
    write_wav("backstab_crit_rail", np.tanh((bell_r * 0.65 + slam_r) * 1.8))

    # 3A. Rift Dagger / Blink / Spin - Cyber Pulse
    tr = np.linspace(0.0, 0.24, int(0.24 * SR), endpoint=False)
    arp = np.sin(TAU * (660.0 + 980.0 * tr) * tr) * np.exp(-tr * 16.0) * 0.65
    air = butter(rng.uniform(-1.0, 1.0, len(tr)), (1200.0, 4500.0), "band") * np.exp(-tr * 20.0) * 0.5
    write_wav("rift_throw_cyber", np.tanh((arp + air) * 1.3))

    tb = np.linspace(0.0, 0.32, int(0.32 * SR), endpoint=False)
    warp = exp_sweep(0.32, 320.0, 1480.0) * np.exp(-tb * 11.0) * 0.7
    chime = (np.sin(TAU * 1046.5 * tb) + 0.6 * np.sin(TAU * 1568.0 * tb)) * np.exp(-tb * 10.0) * 0.45
    write_wav("rift_blink_cyber", np.tanh((warp + chime) * 1.4))

    ts = np.linspace(0.0, 0.34, int(0.34 * SR), endpoint=False)
    whirl = np.sin(TAU * (440.0 + 360.0 * np.sin(ts * 26.0)) * ts) * np.exp(-ts * 9.0) * 0.6
    swish = butter(rng.uniform(-1.0, 1.0, len(ts)), (900.0, 5600.0), "band") * np.exp(-ts * 11.0) * 0.7
    write_wav("rift_spin_cyber", np.tanh((whirl + swish) * 1.5))

    # 3B. Rift Dagger / Blink / Spin - Heavy Rail
    write_wav("rift_throw_rail", np.tanh((exp_sweep(0.24, 520.0, 140.0) * np.exp(-tr * 14.0) + air * 0.7) * 1.6))
    write_wav("rift_blink_rail", np.tanh((exp_sweep(0.32, 190.0, 42.0) * np.exp(-tb * 9.0) + butter(rng.uniform(-1.0, 1.0, len(tb)), 1600.0, "low") * np.exp(-tb * 14.0) * 0.8) * 1.8))
    write_wav("rift_spin_rail", np.tanh((exp_sweep(0.34, 280.0, 62.0) * np.exp(-ts * 9.5) + swish * 0.95) * 1.8))

    # 4A. Shadow Dash - Cyber Pulse
    td = np.linspace(0.0, 0.25, int(0.25 * SR), endpoint=False)
    whoosh_c = butter(rng.uniform(-1.0, 1.0, len(td)), (1000.0, 5800.0), "band") * np.exp(-td * 13.0) * 0.75
    syn_c = exp_sweep(0.25, 480.0, 1180.0) * np.exp(-td * 14.0) * 0.55
    write_wav("dash_cyber", np.tanh((whoosh_c + syn_c) * 1.35))

    t_rst = np.linspace(0.0, 0.30, int(0.30 * SR), endpoint=False)
    triad = (np.sin(TAU * 880.0 * t_rst) + 0.7 * np.sin(TAU * 1108.7 * t_rst) + 0.55 * np.sin(TAU * 1318.5 * t_rst)) * np.exp(-t_rst * 10.5)
    write_wav("dash_reset_cyber", np.tanh((triad * 0.65 + exp_sweep(0.30, 520.0, 1400.0) * np.exp(-t_rst * 14.0) * 0.45) * 1.3))
    write_wav("dash_empower_cyber", np.tanh((exp_sweep(0.30, 380.0, 1280.0) * np.exp(-t_rst * 9.0) + triad * 0.45) * 1.4))

    # 4B. Shadow Dash - Heavy Rail
    whoosh_r = butter(rng.uniform(-1.0, 1.0, len(td)), 1800.0, "low") * np.exp(-td * 11.0) * 0.9
    boom_r = exp_sweep(0.25, 210.0, 46.0) * np.exp(-td * 12.5) * 1.05
    write_wav("dash_rail", np.tanh((whoosh_r + boom_r) * 1.75))
    write_wav("dash_reset_rail", np.tanh((exp_sweep(0.30, 160.0, 480.0) * np.exp(-t_rst * 10.0) + triad * 0.4) * 1.6))
    write_wav("dash_empower_rail", np.tanh((exp_sweep(0.30, 120.0, 340.0) * np.exp(-t_rst * 8.5) + whoosh_r[:len(t_rst)] if len(whoosh_r) >= len(t_rst) else np.pad(whoosh_r, (0, len(t_rst) - len(whoosh_r)))) * 1.65))

    print("Generated 18 procedural SFX variants in", SFX_DIR)


if __name__ == "__main__":
    main()
