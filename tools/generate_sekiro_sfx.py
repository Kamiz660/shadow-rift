"""
Sekiro-inspired Physical Steel & Blade Foley SFX Generator for Shadow Rift.
Builds cohesive, non-electronic, realistic weapon, air-cut, mechanical release,
metallic deflection, and visceral impact SFX using modal steel synthesis,
band-limited impact thuds, and Doppler air-shears (NumPy + SciPy).

Outputs in assets/audio/sfx/:
  - LMB Rifle/Bolt (3 variations):    attack_throw_steel_{0,1,2}.wav
  - Melee Cut/Impact (3 variations):  stab_hit_steel_{0,1,2}.wav
  - Backstab Deathblow:               backstab_crit_steel.wav
  - Q Rift Blade:                     rift_throw_steel_{0,1,2}.wav, rift_blink_steel.wav, rift_spin_steel.wav
  - E Harpoon Mechanical & Pierce:    hunter_throw_steel.wav, harpoon_pierce_steel_{0,1,2}.wav
  - Space Dash & Mark Pop Escalation: dash_steel_{0,1,2}.wav, dash_reset_steel.wav, dash_empower_steel.wav, mark_pop_steel.wav
  - Blade Storm / Parry Deflections:  blade_storm_start_steel.wav, blade_storm_tick_steel.wav,
                                      parry_light_steel.wav, parry_heavy_steel.wav, parry_perfect_steel.wav
  - Grounded Enemy & Hero Impacts:    enemy_attack_steel.wav, player_hurt_steel.wav, boss_slam_steel.wav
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


def write_wav(name: str, audio: np.ndarray, target_peak: float = 0.86) -> None:
    path = os.path.join(SFX_DIR, f"{name}.wav")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    peak = float(np.max(np.abs(audio))) if len(audio) > 0 else 1.0
    if peak > 1e-6:
        audio = audio * (target_peak / peak)
    # Tight 4ms anti-click edge taper
    fade = min(len(audio) // 4, int(0.004 * SR))
    if fade > 2:
        audio = audio.copy()
        audio[:fade] *= np.linspace(0.0, 1.0, fade)
        audio[-fade:] *= np.linspace(1.0, 0.0, fade)
    pcm = (np.clip(audio, -1.0, 1.0) * 32767.0).astype(np.int16)
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm.tobytes())


def butter_bp(audio: np.ndarray, f0: float, f1: float, order: int = 2) -> np.ndarray:
    nyq = SR * 0.5
    lo = max(0.0015, min(0.90, f0 / nyq))
    hi = max(lo + 0.01, min(0.95, f1 / nyq))
    sos = signal.butter(order, [lo, hi], btype="band", output="sos")
    return signal.sosfilt(sos, audio)


def butter_lp(audio: np.ndarray, fc: float, order: int = 2) -> np.ndarray:
    sos = signal.butter(order, max(0.002, min(0.93, fc / (SR * 0.5))), btype="low", output="sos")
    return signal.sosfilt(sos, audio)


def butter_hp(audio: np.ndarray, fc: float, order: int = 2) -> np.ndarray:
    sos = signal.butter(order, max(0.002, min(0.93, fc / (SR * 0.5))), btype="high", output="sos")
    return signal.sosfilt(sos, audio)


def modal_steel(
    dur: float,
    base_freq: float,
    modes: list[tuple[float, float, float]],
    brightness: float = 1.0,
) -> np.ndarray:
    """Inharmonic damped metallic modes: (ratio, amp, decay_rate)."""
    n = int(dur * SR)
    t = np.linspace(0.0, dur, n, endpoint=False)
    out = np.zeros(n, dtype=np.float64)
    for ratio, amp, decay in modes:
        f = base_freq * ratio * brightness
        if f >= SR * 0.45:
            continue
        out += amp * np.sin(TAU * f * t) * np.exp(-t * decay)
    return out


def air_whoosh(rng: np.random.Generator, dur: float, f_lo: float, f_hi: float, peak_frac: float = 0.28) -> np.ndarray:
    n = int(dur * SR)
    t = np.linspace(0.0, dur, n, endpoint=False)
    nz = rng.uniform(-1.0, 1.0, n)
    low = butter_bp(nz, f_lo, (f_lo + f_hi) * 0.55)
    high = butter_bp(nz, (f_lo + f_hi) * 0.45, f_hi)
    peak_t = dur * peak_frac
    env_rise = np.clip(t / max(0.005, peak_t), 0.0, 1.0) ** 1.3
    env_fall = np.exp(-np.maximum(0.0, t - peak_t) * (6.5 / max(0.05, dur)))
    sweep = np.clip(1.0 - t / dur, 0.0, 1.0)
    return (high * sweep * 0.7 + low * (1.0 - sweep * 0.3) * 0.5) * env_rise * env_fall


def physical_thud(dur: float, f_start: float, f_end: float, decay: float, drive: float = 1.6) -> np.ndarray:
    n = int(dur * SR)
    t = np.linspace(0.0, dur, n, endpoint=False)
    k = math.log(max(15.0, f_end) / max(20.0, f_start)) / min(0.06, dur * 0.45)
    freq = np.where(t < 0.045, f_start * np.exp(k * t), f_end)
    phase = np.cumsum(freq) * (TAU / SR)
    transient = np.exp(-t * 165.0) * 0.45
    return np.tanh((np.sin(phase) * np.exp(-t * decay) + transient) * drive)


def layer_offset(base: np.ndarray, add: np.ndarray, offset_sec: float, gain: float = 1.0) -> np.ndarray:
    off = int(offset_sec * SR)
    out = np.zeros(max(len(base), off + len(add)), dtype=np.float64)
    out[:len(base)] += base
    end = off + len(add)
    out[off:end] += add * gain
    return out


def main() -> None:
    rng = np.random.default_rng(1570)  # Sekiro era seed

    blade_modes = [
        (1.00, 0.55, 22.0),
        (2.41, 0.42, 28.0),
        (4.18, 0.28, 36.0),
        (6.83, 0.16, 48.0),
    ]
    clang_modes = [
        (1.00, 0.65, 11.5),
        (1.58, 0.50, 14.0),
        (2.74, 0.45, 17.0),
        (4.32, 0.30, 22.0),
        (6.91, 0.20, 29.0),
    ]

    # 1. LMB Primary Rifle/Crossbow Shot (3 subtle physical variations: sear click + bolt snap + wooden stock kick)
    for idx, (bright, th_f) in enumerate([(0.96, 175.0), (1.03, 195.0), (1.09, 165.0)]):
        snap = butter_bp(rng.uniform(-1.0, 1.0, int(0.14 * SR)), 1200.0 * bright, 5800.0 * bright)
        t_s = np.linspace(0.0, 0.14, len(snap), endpoint=False)
        snap *= np.exp(-t_s * 34.0)
        kick = physical_thud(0.16, th_f, 52.0, 24.0, 1.7)
        steel_pin = modal_steel(0.12, 1620.0, blade_modes, bright) * 0.25
        mix = layer_offset(kick * 0.85, snap * 0.95, 0.002)
        mix = layer_offset(mix, steel_pin, 0.0)
        write_wav(f"attack_throw_steel_{idx}", np.tanh(mix * 1.45), 0.84)
    write_wav("attack_throw_steel", np.tanh(layer_offset(physical_thud(0.16, 185.0, 52.0, 24.0, 1.7), butter_bp(rng.uniform(-1.0, 1.0, int(0.14 * SR)), 1300.0, 5800.0) * np.exp(-np.linspace(0.0, 0.14, int(0.14 * SR), endpoint=False) * 34.0), 0.002) * 1.45), 0.84)

    # 2. LMB Melee Katana Cut & Flesh/Armor Impact (3 variations)
    for idx, (f_root, cut_band) in enumerate([(1480.0, (1600.0, 6400.0)), (1640.0, (1900.0, 7200.0)), (1390.0, (1450.0, 5900.0))]):
        slash_air = air_whoosh(rng, 0.20, cut_band[0], cut_band[1], 0.18)
        flesh_hit = physical_thud(0.22, 145.0, 44.0, 17.5, 1.85)
        edge_bite = modal_steel(0.20, f_root, blade_modes) * 0.35
        mix = layer_offset(slash_air * 0.85, flesh_hit * 0.90, 0.014)
        mix = layer_offset(mix, edge_bite, 0.010)
        write_wav(f"stab_hit_steel_{idx}", np.tanh(mix * 1.55), 0.86)
    # Primary fallback
    write_wav("stab_hit_steel", np.tanh(layer_offset(air_whoosh(rng, 0.20, 1600.0, 6400.0, 0.18) * 0.85, physical_thud(0.22, 145.0, 44.0, 17.5, 1.85), 0.014) * 1.55), 0.86)

    # 3. Backstab Deathblow (distinctive visceral penetration -> heavy thud -> sharp steel ring finish)
    tear = air_whoosh(rng, 0.28, 1200.0, 7400.0, 0.12) * 0.90
    deathblow_boom = physical_thud(0.45, 168.0, 36.0, 8.8, 2.15)
    crunch = butter_bp(rng.uniform(-1.0, 1.0, int(0.18 * SR)), 700.0, 3200.0) * np.exp(-np.linspace(0.0, 0.18, int(0.18 * SR), endpoint=False) * 20.0) * 0.85
    steel_finish = modal_steel(0.55, 920.0, clang_modes, 1.08) * 0.42
    bs_mix = layer_offset(tear, deathblow_boom, 0.015, 1.05)
    bs_mix = layer_offset(bs_mix, crunch, 0.022, 0.85)
    bs_mix = layer_offset(bs_mix, steel_finish, 0.032, 0.65)
    write_wav("backstab_crit_steel", np.tanh(bs_mix * 1.4), 0.90)

    # 4. Q Rift Blade: Sharp Kunai Throw (3 variations), Spatial Blink Shift, & Layered Spin Cleave
    for idx, br in enumerate([0.95, 1.02, 1.08]):
        sheath_draw = modal_steel(0.18, 2150.0, blade_modes, br) * 0.42
        kunai_zip = air_whoosh(rng, 0.20, 1400.0 * br, 6800.0 * br, 0.22)
        write_wav(f"rift_throw_steel_{idx}", np.tanh(layer_offset(sheath_draw, kunai_zip, 0.008) * 1.5), 0.84)
    write_wav("rift_throw_steel", np.tanh(layer_offset(modal_steel(0.18, 2150.0, blade_modes) * 0.42, air_whoosh(rng, 0.20, 1400.0, 6800.0, 0.22), 0.008) * 1.5), 0.84)

    # Teleport: powerful air displacement vacuum snap + heavy cloak snap
    vacuum_in = physical_thud(0.24, 95.0, 210.0, 14.0, 1.5) * 0.65
    cloak_snap = air_whoosh(rng, 0.26, 420.0, 4200.0, 0.35) * 1.05
    heavy_land = physical_thud(0.24, 155.0, 46.0, 14.5, 1.7) * 0.75
    blink_mix = layer_offset(vacuum_in, cloak_snap, 0.01)
    blink_mix = layer_offset(blink_mix, heavy_land, 0.055)
    write_wav("rift_blink_steel", np.tanh(blink_mix * 1.45), 0.86)

    # Spin Cleave: dual crossing blade sweeps + heavy steel bite
    sweep1 = air_whoosh(rng, 0.24, 950.0, 5600.0, 0.20)
    sweep2 = air_whoosh(rng, 0.24, 1300.0, 6800.0, 0.24)
    spin_bite = modal_steel(0.28, 1280.0, clang_modes) * 0.38
    spin_mix = layer_offset(sweep1, sweep2, 0.065, 0.90)
    spin_mix = layer_offset(spin_mix, spin_bite, 0.02)
    spin_mix = layer_offset(spin_mix, physical_thud(0.25, 140.0, 45.0, 13.0, 1.6), 0.03, 0.85)
    write_wav("rift_spin_steel", np.tanh(spin_mix * 1.4), 0.86)

    # 5. E Hunter Harpoon: Mechanical Release + Multi-Target Skewering Pierces
    mech_latch = modal_steel(0.11, 2400.0, blade_modes) * 0.35
    bow_twang = butter_lp(physical_thud(0.22, 230.0, 82.0, 14.0, 1.5), 1400.0) * 0.85
    rope_shear = air_whoosh(rng, 0.26, 1100.0, 6200.0, 0.16) * 0.95
    harp_rel = layer_offset(mech_latch, bow_twang, 0.008)
    harp_rel = layer_offset(harp_rel, rope_shear, 0.012)
    write_wav("hunter_throw_steel", np.tanh(harp_rel * 1.5), 0.86)

    for idx, pitch_b in enumerate([1.0, 1.12, 1.25]):
        skewer = butter_bp(rng.uniform(-1.0, 1.0, int(0.16 * SR)), 1500.0 * pitch_b, 6500.0) * np.exp(-np.linspace(0.0, 0.16, int(0.16 * SR), endpoint=False) * 26.0)
        meat_punch = physical_thud(0.18, 175.0 * pitch_b, 48.0, 18.0, 1.7)
        ring = modal_steel(0.18, 1420.0, blade_modes, pitch_b) * 0.32
        p_mix = layer_offset(meat_punch, skewer, 0.005)
        p_mix = layer_offset(p_mix, ring, 0.003)
        write_wav(f"harpoon_pierce_steel_{idx}", np.tanh(p_mix * 1.55), 0.85)

    # 6. Space Shadow Dash: Aggressive Wind Shear, Mark Detonation & Escalating Dash Reset
    for idx, shift in enumerate([0.95, 1.02, 1.10]):
        wind = air_whoosh(rng, 0.24, 380.0 * shift, 4800.0 * shift, 0.18)
        heel = physical_thud(0.16, 140.0, 48.0, 19.0, 1.5) * 0.6
        write_wav(f"dash_steel_{idx}", np.tanh(layer_offset(heel, wind, 0.006) * 1.5), 0.84)
    write_wav("dash_steel", np.tanh(layer_offset(physical_thud(0.16, 140.0, 48.0, 19.0, 1.5) * 0.6, air_whoosh(rng, 0.24, 380.0, 4800.0, 0.18), 0.006) * 1.5), 0.84)

    # Mark Pop + Dash Reset (heavy snap impact + sharp steel resonance, intensifies with chain)
    mark_det = layer_offset(physical_thud(0.32, 190.0, 38.0, 10.5, 2.0), modal_steel(0.38, 1040.0, clang_modes, 1.15) * 0.55, 0.01)
    mark_det = layer_offset(mark_det, air_whoosh(rng, 0.22, 1800.0, 7200.0, 0.12) * 0.75, 0.008)
    write_wav("mark_pop_steel", np.tanh(mark_det * 1.45), 0.88)
    write_wav("dash_reset_steel", np.tanh(layer_offset(modal_steel(0.28, 1380.0, clang_modes, 1.12) * 0.55, air_whoosh(rng, 0.18, 1500.0, 6800.0, 0.15) * 0.7, 0.004) * 1.45), 0.85)
    write_wav("dash_empower_steel", np.tanh(layer_offset(modal_steel(0.25, 1180.0, blade_modes) * 0.45, air_whoosh(rng, 0.22, 900.0, 5200.0, 0.25) * 0.75, 0.01) * 1.45), 0.82)

    # 7. Blade Storm (Whirling Katana Hurricane)
    ws_start = layer_offset(air_whoosh(rng, 0.42, 600.0, 5200.0, 0.25), modal_steel(0.45, 980.0, clang_modes) * 0.50, 0.03)
    write_wav("blade_storm_start_steel", np.tanh(ws_start * 1.45), 0.86)
    ws_tick = layer_offset(air_whoosh(rng, 0.16, 1700.0, 6600.0, 0.20) * 0.8, modal_steel(0.16, 1820.0, blade_modes) * 0.28, 0.01)
    write_wav("blade_storm_tick_steel", np.tanh(ws_tick * 1.4), 0.80)

    # 8. Parries & Deflections (Light Scrape, Heavy Shield Guard Clang, Perfect Sekiro Deflection Ring!)
    p_light = layer_offset(modal_steel(0.22, 1780.0, blade_modes, 1.05) * 0.65, butter_bp(rng.uniform(-1.0, 1.0, int(0.08 * SR)), 2800.0, 7800.0) * np.exp(-np.linspace(0.0, 0.08, int(0.08 * SR), endpoint=False) * 52.0), 0.0)
    write_wav("parry_light_steel", np.tanh(p_light * 1.5), 0.85)

    p_heavy = layer_offset(physical_thud(0.24, 210.0, 58.0, 13.0, 1.8) * 0.75, modal_steel(0.36, 740.0, clang_modes, 0.92) * 0.75, 0.002)
    write_wav("parry_heavy_steel", np.tanh(p_heavy * 1.5), 0.86)

    p_perf = layer_offset(modal_steel(0.48, 1320.0, clang_modes, 1.18) * 0.85, modal_steel(0.44, 1980.0, blade_modes, 1.1) * 0.55, 0.004)
    p_perf = layer_offset(p_perf, physical_thud(0.18, 260.0, 75.0, 22.0, 1.6) * 0.55, 0.0)
    write_wav("parry_perfect_steel", np.tanh(p_perf * 1.5), 0.88)

    # 9. Physical Enemy & Boss Ground Impacts
    e_atk = layer_offset(air_whoosh(rng, 0.22, 650.0, 4200.0, 0.20) * 0.9, physical_thud(0.22, 155.0, 46.0, 16.0, 1.7), 0.015)
    write_wav("enemy_attack_steel", np.tanh(e_atk * 1.45), 0.84)
    p_hurt = layer_offset(physical_thud(0.26, 135.0, 38.0, 14.0, 1.9), butter_bp(rng.uniform(-1.0, 1.0, int(0.14 * SR)), 900.0, 4200.0) * np.exp(-np.linspace(0.0, 0.14, int(0.14 * SR), endpoint=False) * 28.0) * 0.8, 0.006)
    write_wav("player_hurt_steel", np.tanh(p_hurt * 1.45), 0.86)
    b_slam = layer_offset(physical_thud(0.48, 125.0, 32.0, 7.2, 2.1), butter_lp(rng.uniform(-1.0, 1.0, int(0.36 * SR)), 1200.0) * np.exp(-np.linspace(0.0, 0.36, int(0.36 * SR), endpoint=False) * 9.5) * 0.75, 0.012)
    b_slam = layer_offset(b_slam, modal_steel(0.40, 520.0, clang_modes) * 0.38, 0.005)
    write_wav("boss_slam_steel", np.tanh(b_slam * 1.4), 0.88)

    print("Generated Sekiro Steel & Blade physical SFX kit in", SFX_DIR)


if __name__ == "__main__":
    main()
