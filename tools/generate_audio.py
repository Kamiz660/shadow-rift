"""Procedural audio generator for Shadow Rift (music loops + Soulslike SFX).
Uses Python standard library only (math, struct, wave, random, os) so zero pip installs are required.
Generates:
  - assets/audio/music/combat_loop.wav      (142 BPM driving cyber-synthwave combat loop)
  - assets/audio/music/boss_malakor.wav     (152 BPM urgent industrial-synthwave boss anthem)
  - assets/audio/music/blade_storm_ult.wav  (166 BPM hyper-energizing overdrive surge)
  - Upgraded & new Soulslike combat cues in assets/audio/sfx/*.wav
"""

import math
import os
import random
import struct
import wave

BASE_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MUSIC_DIR = os.path.join(BASE_DIR, "assets", "audio", "music")
SFX_DIR = os.path.join(BASE_DIR, "assets", "audio", "sfx")

TAU = math.pi * 2.0


def midi_to_hz(midi: float) -> float:
    return 440.0 * (2.0 ** ((midi - 69.0) / 12.0))


def clamp(x: float, lo: float = -1.0, hi: float = 1.0) -> float:
    return lo if x < lo else (hi if x > hi else x)


def soft_clip(x: float, drive: float = 1.4) -> float:
    return math.tanh(x * drive)


def write_wav(path: str, samples: list[float], sample_rate: int = 22050, crossfade_samples: int = 0) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    n = len(samples)
    if crossfade_samples > 0 and n > crossfade_samples * 2:
        # Micro-blend loop boundary for seamless click-free looping
        cf = crossfade_samples
        for i in range(cf):
            t = i / float(cf)
            samples[i] = samples[i] * t + samples[n - cf + i] * (1.0 - t)
        samples = samples[: n - cf]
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


def pulse_wave(phase: float, width: float = 0.32) -> float:
    return 1.0 if (phase % 1.0) < width else -1.0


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
    freq = pitch_end + (pitch_start - pitch_end) * math.exp(-local_t * 36.0)
    click = math.exp(-local_t * 140.0) * 0.45
    phase = pitch_end * local_t + ((pitch_start - pitch_end) / 36.0) * (1.0 - math.exp(-local_t * 36.0))
    return math.sin(TAU * phase) * env + click


def synth_snare(local_t: float, rng_val: float, decay: float = 0.14) -> float:
    if local_t < 0.0 or local_t > decay * 1.8:
        return 0.0
    tone = math.sin(TAU * 185.0 * local_t * math.exp(-local_t * 6.0)) * math.exp(-local_t * 28.0) * 0.55
    noise = rng_val * math.exp(-local_t * 22.0) * 0.72
    return tone + noise


def synth_hat(local_t: float, rng_val: float, open_hat: bool = False) -> float:
    rate = 18.0 if open_hat else 68.0
    if local_t < 0.0 or local_t > 0.18:
        return 0.0
    metal = math.sin(TAU * 6200.0 * local_t) * 0.25 + math.sin(TAU * 9100.0 * local_t) * 0.20
    return (rng_val * 0.65 + metal) * math.exp(-local_t * rate)


def generate_music_track(
    filename: str,
    bpm: float,
    bars: int,
    bass_prog: list[int],
    arp_offsets: list[int],
    lead_pattern: list[int],
    intensity: float = 1.0,
    double_kick: bool = False,
) -> None:
    sr = 22050
    beat_dur = 60.0 / bpm
    step_dur = beat_dur / 4.0  # 16th-note grid
    total_steps = bars * 16
    cf_samples = int(0.08 * sr)
    total_samples = int(total_steps * step_dur * sr) + cf_samples

    rng = random.Random(int(bpm * 100) + len(bass_prog))
    noise_buf = [rng.uniform(-1.0, 1.0) for _ in range(total_samples)]

    out = [0.0] * total_samples
    lp_bass = 0.0
    lp_arp = 0.0

    for i in range(total_samples):
        t = i / float(sr)
        step_pos = t / step_dur
        step_idx = int(step_pos) % total_steps
        in_step_t = (step_pos - int(step_pos)) * step_dur
        bar_idx = (step_idx // 16) % len(bass_prog)
        step_in_bar = step_idx % 16

        root_midi = bass_prog[bar_idx]

        # 1. Driving Kick + Snare + Urgent 16th Hat Groove
        beat_step = step_idx % 4
        kick_t = (step_pos - (step_idx - beat_step)) * step_dur
        kick = synth_kick(kick_t, 155.0 + intensity * 15.0, 46.0, 0.15) * 0.72
        if double_kick and (step_in_bar % 4 == 2):
            kick += synth_kick(in_step_t, 138.0, 48.0, 0.11) * 0.45

        snare = 0.0
        if step_in_bar in (4, 12):
            snare = synth_snare(in_step_t, noise_buf[i], 0.14) * (0.62 * intensity)
        elif step_in_bar in (5, 13):
            # carry snare decay smoothly across 2nd 16th
            snare = synth_snare(in_step_t + step_dur, noise_buf[i], 0.14) * (0.58 * intensity)

        hat = synth_hat(in_step_t, noise_buf[i], step_in_bar % 4 == 2) * (0.20 if (step_in_bar % 2 == 1) else 0.11)

        # Sidechain pump envelope synced to quarter-note kicks
        pump = clamp(0.28 + 0.72 * min(1.0, kick_t / (beat_dur * 0.52)), 0.25, 1.0)

        # 2. Rolling Octave Saw Bass (motivates forward pace)
        bass_octave = 12 if (step_in_bar % 2 == 1) else 0
        bass_freq = midi_to_hz(root_midi + bass_octave)
        raw_bass = 0.65 * saw_wave(t * bass_freq) + 0.35 * math.sin(TAU * bass_freq * 0.5 * t)
        lp_bass += (raw_bass - lp_bass) * 0.18
        bass_env = 0.65 + 0.35 * math.exp(-in_step_t * 14.0)
        bass = lp_bass * bass_env * pump * 0.48

        # 3. Energizing 16th Arpeggio Pulse
        arp_note = root_midi + 24 + arp_offsets[step_idx % len(arp_offsets)]
        arp_freq = midi_to_hz(arp_note)
        raw_arp = pulse_wave(t * arp_freq, 0.28) * 0.6 + saw_wave(t * arp_freq * 2.0) * 0.25
        lp_arp += (raw_arp - lp_arp) * (0.24 + 0.14 * intensity)
        arp_env = math.exp(-in_step_t * 16.0)
        arp = lp_arp * arp_env * pump * 0.30

        # 4. Anthemic Power Synth Lead
        lead_step_note = lead_pattern[step_idx % len(lead_pattern)]
        lead = 0.0
        if lead_step_note >= 0:
            lead_freq = midi_to_hz(root_midi + 24 + lead_step_note)
            vibrato = 1.0 + 0.004 * math.sin(TAU * 6.0 * t)
            lead_env = math.exp(-in_step_t * 4.5) * 0.8 + 0.2
            lead = super_saw(t, lead_freq * vibrato) * lead_env * pump * (0.26 * intensity)

        mix = kick + snare + hat + bass + arp + lead
        out[i] = soft_clip(mix, 1.25)

    write_wav(os.path.join(MUSIC_DIR, filename), out, sr, cf_samples)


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
    # 1. Combat Loop: 142 BPM motivating D-minor cyber-synthwave outrun
    generate_music_track(
        "combat_loop.wav",
        bpm=142.0,
        bars=4,
        bass_prog=[38, 41, 43, 45],  # D2 -> F2 -> G2 -> A2
        arp_offsets=[0, 7, 12, 7, 15, 12, 7, 10, 0, 7, 12, 15, 19, 15, 12, 7],
        lead_pattern=[12, -1, 15, 14, 12, -1, 10, 12, 15, -1, 19, 17, 15, -1, 14, 12],
        intensity=1.0,
        double_kick=False,
    )

    # 2. Malakor Boss Theme: 152 BPM urgent Phrygian dominant industrial synthwave
    generate_music_track(
        "boss_malakor.wav",
        bpm=152.0,
        bars=4,
        bass_prog=[38, 39, 43, 39],  # D2 -> Eb2 -> G2 -> Eb2 (Phrygian tension)
        arp_offsets=[0, 1, 7, 12, 13, 12, 7, 1, 0, 4, 7, 12, 16, 13, 12, 7],
        lead_pattern=[12, 13, 16, 12, -1, 19, 17, 16, 13, 12, -1, 16, 17, 19, 24, 19],
        intensity=1.22,
        double_kick=True,
    )

    # 3. Blade Storm Ult Surge: 166 BPM maximum-momentum overdrive
    generate_music_track(
        "blade_storm_ult.wav",
        bpm=166.0,
        bars=4,
        bass_prog=[40, 43, 45, 47],  # E2 -> G2 -> A2 -> B2 (uplifting high drive!)
        arp_offsets=[0, 12, 7, 15, 19, 12, 24, 15, 0, 12, 10, 15, 19, 22, 24, 19],
        lead_pattern=[24, 22, 19, 24, 27, 24, 22, 19, 24, -1, 27, 29, 31, 29, 27, 24],
        intensity=1.35,
        double_kick=True,
    )

    generate_sfx_cues()
    print("Generated music tracks and Soulslike SFX successfully.")


if __name__ == "__main__":
    main()
