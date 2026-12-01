"""Procedural SFX generator for Shadow Rift (Soulslike combat cues).
Uses Python standard library only (math, struct, wave, random, os) so zero pip installs are required.
Generates Soulslike combat & telegraph cues in assets/audio/sfx/*.wav.
"""

import math
import os
import random
import struct
import wave

BASE_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SFX_DIR = os.path.join(BASE_DIR, "assets", "audio", "sfx")

TAU = math.pi * 2.0


def clamp(x: float, lo: float = -1.0, hi: float = 1.0) -> float:
    return lo if x < lo else (hi if x > hi else x)


def soft_clip(x: float, drive: float = 1.4) -> float:
    return math.tanh(x * drive)


def write_wav(path: str, samples: list[float], sample_rate: int = 22050) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    n = len(samples)
    peak = max((abs(s) for s in samples), default=1.0)
    scale = 0.88 / peak if peak > 0.88 else 1.0
    pcm = bytearray(n * 2)
    for idx, s in enumerate(samples):
        v = int(clamp(s * scale) * 32767.0)
        struct.pack_into("<h", pcm, idx * 2, v)

    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(sample_rate)
        wf.writeframes(pcm)


def saw_wave(phase: float) -> float:
    p = phase % 1.0
    return 2.0 * p - 1.0


def super_saw(t: float, freq: float) -> float:
    return (
        0.45 * saw_wave(t * freq)
        + 0.30 * saw_wave(t * freq * 1.0055)
        + 0.25 * saw_wave(t * freq * 0.9945)
    )


def synth_kick(local_t: float, pitch_start: float = 148.0, pitch_end: float = 44.0, decay: float = 0.16) -> float:
    if local_t < 0.0 or local_t > decay * 1.8:
        return 0.0
    env = math.exp(-local_t / (decay * 0.45))
    click = math.exp(-local_t * 140.0) * 0.45
    phase = pitch_end * local_t + ((pitch_start - pitch_end) / 36.0) * (1.0 - math.exp(-local_t * 36.0))
    return math.sin(TAU * phase) * env + click


def generate_sfx_cues() -> None:
    sr = 44100
    rng = random.Random(777)

    def make_noise(n: int) -> list[float]:
        return [rng.uniform(-1.0, 1.0) for _ in range(n)]

    # 1. Melee Windup Cue: sharp steel shing + rising tension sweep (Stalker / Cleaver)
    n = int(0.42 * sr)
    nz = make_noise(n)
    s_melee = []
    for i in range(n):
        t = i / float(sr)
        env = math.sin(min(1.0, t / 0.10) * math.pi * 0.5) * math.exp(-max(0.0, t - 0.08) * 6.8)
        f = 920.0 + t * 1850.0
        ring = math.sin(TAU * f * t) * 0.45 + math.sin(TAU * f * 1.49 * t) * 0.30
        scrape = nz[i] * math.exp(-t * 9.0) * 0.32
        s_melee.append(soft_clip((ring + scrape) * env, 1.3))
    write_wav(os.path.join(SFX_DIR, "enemy_telegraph_melee.wav"), s_melee, sr)

    # 2. Ranged Sniper Windup Cue: capacitor whine lock-on (Archer)
    n = int(0.46 * sr)
    s_ranged = []
    for i in range(n):
        t = i / float(sr)
        p = t / 0.46
        f = 420.0 + (1520.0 * p * p)
        env = min(1.0, t * 14.0) * (1.0 - p * 0.35)
        beep = 1.0 + 0.3 * math.sin(TAU * 26.0 * t)
        s_ranged.append(soft_clip((math.sin(TAU * f * t) * 0.6 + saw_wave(t * f) * 0.2) * env * beep, 1.1) * 0.55)
    write_wav(os.path.join(SFX_DIR, "enemy_telegraph_ranged.wav"), s_ranged, sr)

    # 3. Heavy Seismic Telegraph Cue: sub-bass growl + metallic bell (Juggernaut / Malakor)
    n = int(0.65 * sr)
    nz = make_noise(n)
    s_heavy = []
    for i in range(n):
        t = i / float(sr)
        p = t / 0.65
        env = math.sin(p * math.pi)
        sub = math.sin(TAU * (85.0 + p * 65.0) * t) * 0.7
        clang = math.sin(TAU * 310.0 * t) * math.exp(-t * 4.5) * 0.35
        grit = nz[i] * 0.18
        s_heavy.append(soft_clip((sub + clang + grit) * env, 1.4) * 0.85)
    write_wav(os.path.join(SFX_DIR, "enemy_telegraph_heavy.wav"), s_heavy, sr)

    # 4. Q Arrival Spin Slash (rift_spin.wav): warp whoosh + steel circular cleave
    n = int(0.38 * sr)
    nz = make_noise(n)
    s_spin = []
    lp = 0.0
    for i in range(n):
        t = i / float(sr)
        lp += (nz[i] - lp) * 0.25
        whoosh = lp * math.sin(min(1.0, t / 0.24) * math.pi) * 0.75
        blade = math.sin(TAU * (1240.0 - t * 1400.0) * t) * math.exp(-t * 11.0) * 0.55
        blade += math.sin(TAU * (1860.0 - t * 1600.0) * t) * math.exp(-t * 14.0) * 0.35
        s_spin.append(soft_clip(whoosh + blade, 1.35))
    write_wav(os.path.join(SFX_DIR, "rift_spin.wav"), s_spin, sr)

    # 5. Shadow Dash Empower Chime (dash_empower.wav): sharp harmonic electric prime
    n = int(0.28 * sr)
    s_emp = []
    for i in range(n):
        t = i / float(sr)
        env = math.exp(-t * 12.0)
        sig = (
            math.sin(TAU * 523.25 * t) * 0.4
            + math.sin(TAU * 783.99 * t) * 0.4
            + math.sin(TAU * 1046.5 * t) * 0.3
        )
        s_emp.append(soft_clip(sig * env, 1.2) * 0.7)
    write_wav(os.path.join(SFX_DIR, "dash_empower.wav"), s_emp, sr)

    # 6. Malakor Summon Cast (malakor_summon.wav): resonant dark portal horn
    n = int(0.75 * sr)
    s_sum = []
    for i in range(n):
        t = i / float(sr)
        env = math.sin(min(1.0, t / 0.15) * math.pi * 0.5) * math.exp(-max(0.0, t - 0.12) * 3.8)
        horn = super_saw(t, 110.0) * 0.45 + super_saw(t, 164.81) * 0.35 + math.sin(TAU * 55.0 * t) * 0.5
        s_sum.append(soft_clip(horn * env, 1.35) * 0.8)
    write_wav(os.path.join(SFX_DIR, "malakor_summon.wav"), s_sum, sr)

    # 7. Weightier Normal Throw (attack_throw.wav): deeper low-whoosh for 1.6x heavy blade
    n = int(0.16 * sr)
    nz = make_noise(n)
    s_throw = []
    lp = 0.0
    for i in range(n):
        t = i / float(sr)
        lp += (nz[i] - lp) * 0.18
        env = math.exp(-t * 22.0)
        thump = math.sin(TAU * (240.0 - t * 700.0) * t) * 0.55
        s_throw.append(soft_clip((lp * 0.75 + thump) * env, 1.3))
    write_wav(os.path.join(SFX_DIR, "attack_throw.wav"), s_throw, sr)

    # 8. Heavier Boss Slam with synthetic hall tail (boss_slam.wav)
    n = int(0.68 * sr)
    nz = make_noise(n)
    s_slam = [0.0] * n
    for i in range(n):
        t = i / float(sr)
        impact = synth_kick(t, 130.0, 32.0, 0.28) * 0.95
        crunch = nz[i] * math.exp(-t * 14.0) * 0.55
        s_slam[i] = soft_clip(impact + crunch, 1.55)
    # Add short multi-tap hall reverb tail
    delay = int(0.055 * sr)
    for i in range(delay, n):
        s_slam[i] = clamp(s_slam[i] + s_slam[i - delay] * 0.38)
    write_wav(os.path.join(SFX_DIR, "boss_slam.wav"), s_slam, sr)


def main() -> None:
    generate_sfx_cues()
    print("Generated Soulslike SFX successfully.")


if __name__ == "__main__":
    main()
