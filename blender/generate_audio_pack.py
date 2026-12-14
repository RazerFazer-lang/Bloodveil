"""
Bloodveil Studio-Grade Dark Fantasy Audio Pack Generator
Runs using Blender 5.2's bundled Python + NumPy to render crisp 44.1 kHz 16-bit WAV
weapons, impacts, blood foley, elemental combos, UI iron clicks & dynamic Gothic music loops!
"""
import os
import math
import wave
import numpy as np

OUT_DIR = r"C:\Users\nicoh\.gemini\antigravity\scratch\bloodveil\assets\audio"
os.makedirs(OUT_DIR, exist_ok=True)
SR = 44100

def save_wav(filename: str, samples: np.ndarray):
    path = os.path.join(OUT_DIR, filename)
    peak = np.max(np.abs(samples))
    if peak > 0.96:
        samples = samples / peak * 0.96
    pcm = np.clip(samples * 32767.0, -32768, 32767).astype(np.int16)
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm.tobytes())
    print(f"AUDIO_SAVED: {filename} ({len(samples)/SR:.2f}s)")

def lowpass(x: np.ndarray, cutoff_hz: float) -> np.ndarray:
    rc = 1.0 / (2.0 * math.pi * max(20.0, cutoff_hz))
    dt = 1.0 / SR
    a = dt / (rc + dt)
    y = np.zeros_like(x)
    cur = 0.0
    for i in range(len(x)):
        cur += a * (x[i] - cur)
        y[i] = cur
    return y

def highpass(x: np.ndarray, cutoff_hz: float) -> np.ndarray:
    return x - lowpass(x, cutoff_hz)

def soft_clip(x: np.ndarray, drive: float = 2.0) -> np.ndarray:
    return np.tanh(x * drive) / math.tanh(drive)

def noise(n: int, seed: int = 1) -> np.ndarray:
    rng = np.random.default_rng(seed)
    return rng.uniform(-1.0, 1.0, n)

def sweep_sine(f0: float, f1: float, dur: float, exp_curve: bool = True) -> np.ndarray:
    n = int(SR * dur)
    t = np.linspace(0.0, 1.0, n, endpoint=False)
    if exp_curve and f0 > 0 and f1 > 0:
        freqs = f0 * ((f1 / f0) ** t)
    else:
        freqs = f0 + (f1 - f0) * t
    phase = 2.0 * math.pi * np.cumsum(freqs) / SR
    return np.sin(phase)

def make_sfx():
    # 1. Scythe Slash (heavy steel whoosh + metallic ring + sub thump)
    dur = 0.34
    n = int(SR * dur)
    t = np.linspace(0, dur, n, endpoint=False)
    env_w = np.sin(np.minimum(t / 0.09, 1.0) * math.pi * 0.5) * np.exp(-t * 9.5)
    whoosh = lowpass(highpass(noise(n, 11), 320), 2600) * env_w * 0.85
    steel = (np.sin(2*math.pi*1180*t) * 0.3 + np.sin(2*math.pi*1790*t) * 0.22 + np.sin(2*math.pi*2640*t) * 0.14) * np.exp(-t * 14.0)
    sub = sweep_sine(140, 42, dur) * np.exp(-t * 11.0) * 0.65
    save_wav("sfx_scythe_slash.wav", soft_clip(whoosh + steel * 0.45 + sub, 1.6))

    # 2. Blood Dagger Throw (fast crisp blade flick)
    dur = 0.14
    n = int(SR * dur)
    t = np.linspace(0, dur, n, endpoint=False)
    flick = highpass(noise(n, 12), 1800) * np.exp(-t * 28.0) * 0.7
    zing = sweep_sine(2400, 950, dur) * np.exp(-t * 24.0) * 0.45
    save_wav("sfx_dagger_throw.wav", flick + zing)

    # 3. Frost Crossbow Cast (crystalline ice chimes + cold air)
    dur = 0.26
    n = int(SR * dur)
    t = np.linspace(0, dur, n, endpoint=False)
    chimes = (np.sin(2*math.pi*1760*t) + 0.7*np.sin(2*math.pi*2637*t) + 0.5*np.sin(2*math.pi*3520*t)) * np.exp(-t * 13.0) * 0.25
    ice_air = highpass(noise(n, 13), 3200) * np.exp(-t * 15.0) * 0.38
    save_wav("sfx_frost_cast.wav", chimes + ice_air)

    # 4. Hellfire Nova (booming ignition + roar)
    dur = 0.58
    n = int(SR * dur)
    t = np.linspace(0, dur, n, endpoint=False)
    boom = sweep_sine(135, 32, dur) * np.exp(-t * 5.2) * 0.9
    roar = lowpass(noise(n, 14), 950) * np.sin(np.minimum(t / 0.06, 1.0) * math.pi * 0.5) * np.exp(-t * 4.5) * 0.85
    crackle = highpass(noise(n, 15), 2400) * (np.abs(noise(n, 16)) > 0.82) * np.exp(-t * 5.0) * 0.4
    save_wav("sfx_fire_nova.wav", soft_clip(boom + roar + crackle, 2.2))

    # 5. Lightning Strike (electric snap + thunder crack)
    dur = 0.48
    n = int(SR * dur)
    t = np.linspace(0, dur, n, endpoint=False)
    snap = highpass(noise(n, 17), 900) * np.exp(-t * 32.0) * 1.1
    zap = sweep_sine(3800, 180, dur) * np.exp(-t * 18.0) * 0.55
    thunder = lowpass(noise(n, 18), 420) * np.exp(-t * 5.0) * 0.95
    sub = sweep_sine(110, 28, dur) * np.exp(-t * 6.0) * 0.8
    save_wav("sfx_lightning_strike.wav", soft_clip(snap + zap + thunder + sub, 2.4))

    # 6. Plague Flask Splash (glass break + toxic hiss)
    dur = 0.32
    n = int(SR * dur)
    t = np.linspace(0, dur, n, endpoint=False)
    glass = (np.sin(2*math.pi*3100*t) + np.sin(2*math.pi*4450*t) + np.sin(2*math.pi*5800*t)) * np.exp(-t * 35.0) * 0.25
    fizz = highpass(lowpass(noise(n, 19), 4200), 1100) * np.exp(-t * 7.5) * 0.55
    save_wav("sfx_plague_splash.wav", glass + fizz)

    # 7. Hit Flesh (punchy meaty impact)
    dur = 0.12
    n = int(SR * dur)
    t = np.linspace(0, dur, n, endpoint=False)
    thump = sweep_sine(195, 52, dur) * np.exp(-t * 24.0) * 0.85
    crunch = lowpass(noise(n, 20), 1800) * np.exp(-t * 28.0) * 0.55
    save_wav("sfx_hit_flesh.wav", soft_clip(thump + crunch, 1.8))

    # 8. Hit Crit (heavy crunch + steel harmonic + sub drop)
    dur = 0.24
    n = int(SR * dur)
    t = np.linspace(0, dur, n, endpoint=False)
    thump = sweep_sine(240, 44, dur) * np.exp(-t * 14.0) * 0.95
    ring = (np.sin(2*math.pi*1320*t) * 0.4 + np.sin(2*math.pi*1980*t) * 0.3) * np.exp(-t * 13.0)
    crunch = lowpass(noise(n, 21), 2800) * np.exp(-t * 20.0) * 0.65
    save_wav("sfx_hit_crit.wav", soft_clip(thump + ring + crunch, 2.1))

    # 9. Blood Splat (juicy wet resonant splatter)
    dur = 0.22
    n = int(SR * dur)
    t = np.linspace(0, dur, n, endpoint=False)
    squelch = sweep_sine(480, 95, dur) * (0.6 + 0.4 * np.sin(2*math.pi*42*t)) * np.exp(-t * 14.0) * 0.65
    wet = lowpass(highpass(noise(n, 22), 260), 1900) * np.exp(-t * 16.0) * 0.75
    save_wav("sfx_blood_splat.wav", soft_clip(squelch + wet, 1.7))

    # 10. BLOOD EXPLOSION (HUGE seismic detonation + visceral burst!)
    dur = 0.68
    n = int(SR * dur)
    t = np.linspace(0, dur, n, endpoint=False)
    sub = sweep_sine(150, 26, dur) * np.exp(-t * 4.6) * 1.25
    mid_blast = lowpass(noise(n, 23), 1200) * np.exp(-t * 6.5) * 0.95
    wet_burst = sweep_sine(620, 85, dur) * np.exp(-t * 9.5) * 0.55
    sizzle = highpass(noise(n, 24), 2200) * np.exp(-t * 7.5) * 0.35
    save_wav("sfx_blood_explosion.wav", soft_clip(sub + mid_blast + wet_burst + sizzle, 2.6))

    # 11. Shatter Co-op Combo (explosive ice shatter + thunder)
    dur = 0.55
    n = int(SR * dur)
    t = np.linspace(0, dur, n, endpoint=False)
    shards = sum(np.sin(2*math.pi*f*t) * np.exp(-t * (10 + i*2)) for i, f in enumerate([1950, 2780, 3620, 4890, 6100])) * 0.16
    boom = sweep_sine(180, 36, dur) * np.exp(-t * 6.0) * 0.9
    crack = highpass(noise(n, 25), 1600) * np.exp(-t * 12.0) * 0.65
    save_wav("sfx_shatter_combo.wav", soft_clip(shards + boom + crack, 2.0))

    # 12. Shadow Dash (dark cloak whoosh)
    dur = 0.22
    n = int(SR * dur)
    t = np.linspace(0, dur, n, endpoint=False)
    env = np.sin(np.minimum(t / 0.05, 1.0) * math.pi * 0.5) * np.exp(-t * 12.0)
    air = lowpass(highpass(noise(n, 26), 240), 1650) * env * 0.85
    tone = sweep_sine(220, 460, dur) * env * 0.32
    save_wav("sfx_dash.wav", air + tone)

    # 13. XP Gem Pickup (bright crystalline glass ping)
    dur = 0.16
    n = int(SR * dur)
    t = np.linspace(0, dur, n, endpoint=False)
    ping = (np.sin(2*math.pi*880*t)*0.55 + np.sin(2*math.pi*1760*t)*0.3 + np.sin(2*math.pi*2640*t)*0.15) * np.exp(-t * 18.0)
    save_wav("sfx_xp_gem.wav", ping * 0.7)

    # 14. Level Up (epic Dark Fantasy Gothic Organ & Shimmer Chord: D Minor -> Major Lift)
    dur = 0.95
    n = int(SR * dur)
    t = np.linspace(0, dur, n, endpoint=False)
    env = np.sin(np.minimum(t / 0.06, 1.0) * math.pi * 0.5) * np.exp(-t * 2.4)
    chord_freqs = [146.83, 293.66, 440.0, 587.33, 739.99, 880.0]
    sig = np.zeros(n)
    for idx, f in enumerate(chord_freqs):
        sig += (np.sin(2*math.pi*f*t) * 0.6 + np.sin(4*math.pi*f*t) * 0.25 + np.sin(6*math.pi*f*t) * 0.15) / len(chord_freqs)
    save_wav("sfx_level_up.wav", soft_clip(sig * env * 1.35, 1.5))

    # 15. Boss Chest Jackpot Fanfare (rising slot arpeggio + golden chord)
    dur = 1.25
    n = int(SR * dur)
    t = np.linspace(0, dur, n, endpoint=False)
    sig = np.zeros(n)
    notes = [293.66, 369.99, 440.0, 587.33, 739.99, 880.0, 1174.66]
    step = int(0.095 * SR)
    for i, f in enumerate(notes):
        s0 = i * step
        s1 = min(n, s0 + int(0.42 * SR))
        lt = np.linspace(0, (s1 - s0) / SR, s1 - s0, endpoint=False)
        e = np.exp(-lt * 6.5)
        sig[s0:s1] += (np.sin(2*math.pi*f*lt)*0.65 + np.sin(4*math.pi*f*lt)*0.35) * e * 0.45
    save_wav("sfx_boss_chest.wav", soft_clip(sig, 1.6))

    # 16. Gothic Announcer War-Horn (BLOODLUST / S-RANK / BOSS)
    dur = 1.05
    n = int(SR * dur)
    t = np.linspace(0, dur, n, endpoint=False)
    env = np.sin(np.minimum(t / 0.12, 1.0) * math.pi * 0.5) * np.exp(-t * 2.1)
    horn = np.zeros(n)
    for f in [73.42, 110.0, 146.83, 220.0, 293.66]:
        ph = 2*math.pi*f*t
        horn += (np.sin(ph) + 0.5*np.sin(2*ph) + 0.35*np.sin(3*ph) + 0.2*np.sin(4*ph)) * 0.14
    save_wav("sfx_announcer_horn.wav", soft_clip(horn * env * 1.4, 2.2))

    # 17 & 18. Forged-Iron UI Hover & Click
    dur = 0.055
    n = int(SR * dur)
    t = np.linspace(0, dur, n, endpoint=False)
    save_wav("sfx_ui_hover.wav", (np.sin(2*math.pi*1650*t)*0.3 + highpass(noise(n, 27), 4000)*0.2) * np.exp(-t * 55.0))
    dur = 0.095
    n = int(SR * dur)
    t = np.linspace(0, dur, n, endpoint=False)
    clank = (sweep_sine(420, 110, dur)*0.65 + np.sin(2*math.pi*1420*t)*0.3 + lowpass(noise(n, 28), 2200)*0.45) * np.exp(-t * 32.0)
    save_wav("sfx_ui_click.wav", soft_clip(clank, 1.8))

def synth_organ_note(freq: float, dur: float, amp: float = 0.25) -> np.ndarray:
    n = int(SR * dur)
    t = np.linspace(0, dur, n, endpoint=False)
    env = np.minimum(t / 0.03, 1.0) * np.minimum((dur - t) / 0.06, 1.0)
    w = (np.sin(2*math.pi*freq*t)*0.5 + np.sin(4*math.pi*freq*t)*0.28 +
         np.sin(6*math.pi*freq*t)*0.14 + np.sin(8*math.pi*freq*t)*0.08)
    return w * env * amp

def synth_kick(dur: float = 0.18) -> np.ndarray:
    n = int(SR * dur)
    t = np.linspace(0, dur, n, endpoint=False)
    return soft_clip(sweep_sine(135, 38, dur) * np.exp(-t * 15.0) * 1.2, 2.0)

def synth_snare(dur: float = 0.14, seed: int = 99) -> np.ndarray:
    n = int(SR * dur)
    t = np.linspace(0, dur, n, endpoint=False)
    return (highpass(noise(n, seed), 700) * np.exp(-t * 20.0) * 0.55 + sweep_sine(210, 95, dur) * np.exp(-t * 25.0) * 0.45)

def make_music():
    # 1. HUB CATHEDRAL: Haunting Dark Pipe Organ in D Minor (8s seamless loop)
    dur = 8.0
    n = int(SR * dur)
    buf = np.zeros(n)
    chords = [
        [73.42, 146.83, 220.0, 261.63, 349.23],   # Dm7
        [58.27, 116.54, 174.61, 220.0, 293.66],   # Bbmaj7
        [65.41, 130.81, 196.00, 261.63, 329.63],  # C
        [55.00, 110.00, 164.81, 220.0, 277.18],   # A7
    ]
    seg = int(2.0 * SR)
    for ci, ch in enumerate(chords):
        s0 = ci * seg
        for f in ch:
            buf[s0:s0+seg] += synth_organ_note(f, 2.0, 0.13)
    save_wav("music_hub.wav", lowpass(buf, 2200) * 0.72)

    # 2. WAVE COMBAT: Driving Castlevania / Vampire-Survivors Gothic Synth + Drums (132 BPM, 4 bars)
    bpm = 132.0
    step_d = 60.0 / bpm / 2.0 # eighth note
    bass_seq = [73.42, 73.42, 87.31, 73.42, 110.0, 98.0, 87.31, 82.41,
                58.27, 58.27, 73.42, 58.27, 87.31, 82.41, 73.42, 65.41,
                65.41, 65.41, 82.41, 65.41, 98.0, 87.31, 82.41, 73.42,
                55.00, 55.00, 65.41, 73.42, 82.41, 98.0, 110.0, 82.41]
    lead_seq = [293.66, 349.23, 440.0, 349.23, 587.33, 523.25, 440.0, 392.0,
                233.08, 293.66, 349.23, 293.66, 440.0, 392.0, 349.23, 329.63,
                261.63, 329.63, 392.0, 329.63, 523.25, 440.0, 392.0, 349.23,
                220.0, 277.18, 329.63, 440.0, 554.37, 440.0, 329.63, 277.18]
    step_n = int(step_d * SR)
    total = step_n * len(bass_seq)
    buf = np.zeros(total)
    kick = synth_kick(0.16)
    snare = synth_snare(0.13)
    for i in range(len(bass_seq)):
        s0 = i * step_n
        lt = np.linspace(0, step_d, step_n, endpoint=False)
        env = np.exp(-lt * 8.0)
        # Sawtooth-like driving bass + Gothic harpsichord lead
        bf = bass_seq[i]
        bass = (np.sin(2*math.pi*bf*lt) + 0.5*np.sin(4*math.pi*bf*lt) + 0.25*np.sin(6*math.pi*bf*lt)) * env * 0.26
        lf = lead_seq[i]
        lead = (np.sin(2*math.pi*lf*lt)*0.55 + np.sin(4*math.pi*lf*lt)*0.3 + np.sin(6*math.pi*lf*lt)*0.15) * np.exp(-lt * 10.5) * 0.20
        buf[s0:s0+step_n] += bass + lead
        if i % 4 == 0:
            kn = min(len(kick), total - s0)
            buf[s0:s0+kn] += kick[:kn] * 0.48
        if i % 4 == 2:
            sn = min(len(snare), total - s0)
            buf[s0:s0+sn] += snare[:sn] * 0.34
    save_wav("music_wave.wav", soft_clip(buf, 1.5) * 0.72)

    # 3. BOSS & BLOODLUST: Fast Relentless 160 BPM Gothic Metal Overdrive!
    for name, mult in [("music_boss.wav", 1.0), ("music_bloodlust.wav", 1.12)]:
        bpm_b = 156.0 * mult
        sd = 60.0 / bpm_b / 2.0
        sn_i = int(sd * SR)
        seq = [73.42, 73.42, 77.78, 73.42, 110.0, 103.83, 87.31, 77.78,
               73.42, 73.42, 87.31, 98.0, 110.0, 116.54, 110.0, 82.41]
        tot = sn_i * len(seq)
        b2 = np.zeros(tot)
        for i, bf in enumerate(seq):
            s0 = i * sn_i
            lt = np.linspace(0, sd, sn_i, endpoint=False)
            e = np.exp(-lt * 9.0)
            riff = soft_clip(np.sin(2*math.pi*bf*lt) + 0.6*np.sin(4*math.pi*bf*lt) + 0.4*np.sin(6*math.pi*bf*lt), 2.8) * e * 0.25
            hi = np.sin(2*math.pi*(bf*4.0)*lt) * np.exp(-lt * 12.0) * 0.18
            b2[s0:s0+sn_i] += riff + hi
            if i % 2 == 0:
                kn = min(len(kick), tot - s0)
                b2[s0:s0+kn] += kick[:kn] * 0.55
            if i % 4 == 2:
                sn = min(len(snare), tot - s0)
                b2[s0:s0+sn] += snare[:sn] * 0.42
        save_wav(name, soft_clip(b2, 1.9) * 0.75)

if __name__ == "__main__":
    make_sfx()
    make_music()
    print("ALL_AUDIO_DONE")
