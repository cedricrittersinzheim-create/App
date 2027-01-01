import os, wave, math
import numpy as np

PROJ_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SR = 22050


def save_wav(name: str, samples: np.ndarray):
    s = np.clip(samples, -0.95, 0.95)
    pcm = (s * 32767.0).astype(np.int16)
    path = os.path.join(PROJ_DIR, name)
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm.tobytes())
    print(f"Saved {name} ({len(pcm)/SR:.2f}s, {os.path.getsize(path)} bytes)")


def lowpass(x: np.ndarray, cutoff_hz: float) -> np.ndarray:
    alpha = min(0.99, (2.0 * math.pi * cutoff_hz) / (SR + 2.0 * math.pi * cutoff_hz))
    y = np.zeros_like(x)
    acc = 0.0
    for i in range(len(x)):
        acc += alpha * (x[i] - acc)
        y[i] = acc
    return y


def bandpass_fft(x: np.ndarray, lo: float, hi: float) -> np.ndarray:
    X = np.fft.rfft(x)
    freqs = np.fft.rfftfreq(len(x), 1.0 / SR)
    mask = (freqs >= lo) & (freqs <= hi)
    X[~mask] = 0.0
    return np.fft.irfft(X, n=len(x))


def fade_loop(x: np.ndarray, fade_sec: float = 0.12) -> np.ndarray:
    n = int(fade_sec * SR)
    w = np.linspace(0, 1, n)
    out = x.copy()
    out[:n] = out[:n] * w + out[-n:] * (1 - w)
    return out[:-n]


def main():
    rng = np.random.default_rng(2027)

    # 1. m8_clink.wav — bright metallic smith/coin clink
    t = np.linspace(0, 0.45, int(SR * 0.45), endpoint=False)
    sig = (0.45 * np.sin(2 * math.pi * 1680 * t) * np.exp(-t * 14) +
           0.35 * np.sin(2 * math.pi * 2520 * t) * np.exp(-t * 18) +
           0.20 * np.sin(2 * math.pi * 3890 * t) * np.exp(-t * 26))
    save_wav("m8_clink.wav", sig * 0.7)

    # 2. m8_hammer.wav — two warm rhythmic hammer strikes
    t = np.linspace(0, 0.9, int(SR * 0.9), endpoint=False)
    sig = np.zeros_like(t)
    for t0 in (0.05, 0.46):
        dt = np.maximum(0.0, t - t0)
        m = (t >= t0).astype(np.float32)
        thud = np.sin(2 * math.pi * 165 * dt) * np.exp(-dt * 28)
        ring = (0.35 * np.sin(2 * math.pi * 920 * dt) + 0.2 * np.sin(2 * math.pi * 1480 * dt)) * np.exp(-dt * 18)
        hit = bandpass_fft(rng.normal(0, 1, len(t)), 400, 2600) * np.exp(-dt * 65)
        sig += m * (thud * 0.5 + ring * 0.35 + hit * 0.3)
    save_wav("m8_hammer.wav", sig * 0.75)

    # 3. m8_wood.wav — crisp woodcutter axe chop into timber
    t = np.linspace(0, 0.55, int(SR * 0.55), endpoint=False)
    body = np.sin(2 * math.pi * 135 * t) * np.exp(-t * 24) + 0.5 * np.sin(2 * math.pi * 290 * t) * np.exp(-t * 36)
    crack = bandpass_fft(rng.normal(0, 1, len(t)), 600, 3200) * np.exp(-t * 48)
    save_wav("m8_wood.wav", (body * 0.55 + crack * 0.45) * 0.8)

    # 4. m8_saw.wav — rhythmic back-and-forth wood saw
    t = np.linspace(0, 1.1, int(SR * 1.1), endpoint=False)
    env = np.abs(np.sin(math.pi * t / 0.55)) ** 0.7
    rasp = bandpass_fft(rng.normal(0, 1, len(t)), 900, 3600)
    save_wav("m8_saw.wav", rasp * env * 0.45)

    # 5. m8_quarry.wav — crisp pickaxe/chisel on stone
    t = np.linspace(0, 0.7, int(SR * 0.7), endpoint=False)
    sig = np.zeros_like(t)
    for t0, f0 in ((0.04, 1340), (0.36, 1480)):
        dt = np.maximum(0.0, t - t0)
        m = (t >= t0).astype(np.float32)
        ping = np.sin(2 * math.pi * f0 * dt) * np.exp(-dt * 32)
        grit = bandpass_fft(rng.normal(0, 1, len(t)), 1000, 4800) * np.exp(-dt * 38)
        sig += m * (ping * 0.4 + grit * 0.5)
    save_wav("m8_quarry.wav", sig * 0.7)

    # 6. m8_forester.wav — gentle leaves rustle + soft earth pat
    t = np.linspace(0, 0.9, int(SR * 0.9), endpoint=False)
    rustle = bandpass_fft(rng.normal(0, 1, len(t)), 1200, 4500) * np.sin(math.pi * t / 0.9) ** 1.4
    pat = np.sin(2 * math.pi * 110 * np.maximum(0, t - 0.35)) * np.exp(-np.maximum(0, t - 0.35) * 28) * (t >= 0.35)
    save_wav("m8_forester.wav", rustle * 0.30 + pat * 0.45)

    # 7. m8_loom.wav — rhythmic wooden weaving shuttle clack
    t = np.linspace(0, 0.85, int(SR * 0.85), endpoint=False)
    sig = np.zeros_like(t)
    for t0, f0 in ((0.05, 420), (0.28, 360), (0.50, 440)):
        dt = np.maximum(0.0, t - t0)
        m = (t >= t0).astype(np.float32)
        clack = np.sin(2 * math.pi * f0 * dt) * np.exp(-dt * 45)
        sig += m * clack * 0.55
    save_wav("m8_loom.wav", sig)

    # 8. m8_hoof.wav — clip-clop hooves on dirt path
    t = np.linspace(0, 0.75, int(SR * 0.75), endpoint=False)
    sig = np.zeros_like(t)
    for t0, f0 in ((0.04, 240), (0.20, 310), (0.44, 230), (0.60, 295)):
        dt = np.maximum(0.0, t - t0)
        m = (t >= t0).astype(np.float32)
        sig += m * (np.sin(2 * math.pi * f0 * dt) * np.exp(-dt * 42) * 0.45 +
                    bandpass_fft(rng.normal(0, 1, len(t)), 500, 1800) * np.exp(-dt * 60) * 0.25)
    save_wav("m8_hoof.wav", sig * 0.75)

    # 9. m8_step.wav — two soft footsteps on grass/path
    t = np.linspace(0, 0.65, int(SR * 0.65), endpoint=False)
    sig = np.zeros_like(t)
    for t0 in (0.05, 0.36):
        dt = np.maximum(0.0, t - t0)
        m = (t >= t0).astype(np.float32)
        sig += m * (bandpass_fft(rng.normal(0, 1, len(t)), 250, 1400) * np.exp(-dt * 34) * 0.45 +
                    np.sin(2 * math.pi * 95 * dt) * np.exp(-dt * 38) * 0.25)
    save_wav("m8_step.wav", sig * 0.7)

    # 10. m8_splash.wav — pleasant water splash with rising droplet
    t = np.linspace(0, 0.75, int(SR * 0.75), endpoint=False)
    spray = bandpass_fft(rng.normal(0, 1, len(t)), 500, 3800) * np.exp(-t * 5.5) * (1.0 - np.exp(-t * 45))
    drop = np.sin(2 * math.pi * (420 + 680 * t) * t) * np.exp(-t * 14) * 0.35
    save_wav("m8_splash.wav", spray * 0.5 + drop)

    # 11. m8_water.wav — gentle looping brook
    t = np.linspace(0, 2.12, int(SR * 2.12), endpoint=False)
    n = bandpass_fft(rng.normal(0, 1, len(t)), 320, 2200)
    mod = 0.75 + 0.25 * np.sin(2 * math.pi * 0.9 * t) * np.cos(2 * math.pi * 1.4 * t)
    save_wav("m8_water.wav", fade_loop(n * mod * 0.32))

    # 12. m8_rain.wav — gentle looping rain shower
    t = np.linspace(0, 2.12, int(SR * 2.12), endpoint=False)
    n = bandpass_fft(rng.normal(0, 1, len(t)), 600, 5200)
    save_wav("m8_rain.wav", fade_loop(n * 0.28))

    # 13. m8_wind.wav — soft looping breeze
    t = np.linspace(0, 2.12, int(SR * 2.12), endpoint=False)
    n = bandpass_fft(rng.normal(0, 1, len(t)), 140, 720)
    swell = 0.65 + 0.35 * np.sin(2 * math.pi * 0.5 * t)
    save_wav("m8_wind.wav", fade_loop(n * swell * 0.36))

    print("STAGE_D_SOUNDS_DONE count=13")


if __name__ == "__main__":
    main()
