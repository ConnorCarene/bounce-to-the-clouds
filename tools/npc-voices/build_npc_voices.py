"""Makes the NPC voice blips (src/shared/VoiceConfig.luau) from scratch: numpy synthesis, no samples.

    python3 build_npc_voices.py <out dir>     needs numpy and ffmpeg

npc-voices.ogg: SLOT seconds per blip, CLIPS per speaker, speakers in the order of VOICES (the `slot`
numbers in VoiceConfig). npc-voices-preview.mp3: every speaker reading a line with the game's timing.
"""
import pathlib, re, subprocess, sys, wave
import numpy as np

SR, SLOT, CLIPS = 44100, 0.25, 3
PI2 = 2 * np.pi
# Each speaker's three clips are small steps apart, so a sentence has a tune.
STEPS = (1.0, 1.122, 0.917)


def phase(freq):
    return PI2 * np.cumsum(freq) / SR


def harmonics(freq, amps):
    """A tone with the given overtones, leaving out any above 16 kHz."""
    p = phase(freq)
    return sum(a * np.sin(n * p) * (n * freq < 16000) for n, a in enumerate(amps, 1))


def pulse(freq, duty, top=24):
    return harmonics(freq, [2 * np.sin(np.pi * n * duty) / (np.pi * n) for n in range(1, top)])


def mouth(freq, peaks, top=40, tilt=1.0):
    """A buzz shaped by vowel resonances: peaks are (Hz, width, gain)."""
    f0, amps = float(np.mean(freq)), []
    for n in range(1, top):
        f = n * f0
        amps.append(sum(g / (1 + ((f - c) / w) ** 2) for c, w, g in peaks) / n**tilt)
    return harmonics(freq, amps)


def env(length, attack, decay):
    t = np.arange(int(length * SR)) / SR
    e = np.minimum(t / attack, 1) * np.exp(-np.maximum(t - attack, 0) / decay)
    return e * np.minimum((length - t) / 0.012, 1)


def slide(length, a, b, curve=1.0):
    t = np.linspace(0, 1, int(length * SR))
    return a * (b / a) ** (t**curve)


def puff(k, i):
    f = slide(0.075, 820 * k, 1120 * k)
    return harmonics(f, [1, 0.25, 0.08]) * env(0.075, 0.006, 0.05)


def pip(k, i):
    f = slide(0.06, 560 * k, 540 * k)
    return pulse(f, 0.25) * env(0.06, 0.002, 0.06)


def boing(k, i):
    f = slide(0.095, 300 * k, 640 * k, 0.6)
    f *= 1 + 0.05 * np.sin(PI2 * 34 * np.arange(len(f)) / SR)
    return harmonics(f, [1, 0, 0.35, 0, 0.12]) * env(0.095, 0.003, 0.06)


def wendell(k, i):
    f = slide(0.085, 250 * k, 215 * k)
    vowel = [(620, 120, 1), (1150, 180, 0.9), (2500, 300, 0.35)]
    return mouth(f, vowel, tilt=0.5) * env(0.085, 0.006, 0.07)


def tally(k, i):
    a = pulse(slide(0.03, 660 * k, 660 * k), 0.5) * env(0.03, 0.002, 0.05)
    b = pulse(slide(0.055, 880 * k, 880 * k), 0.5) * env(0.055, 0.002, 0.035)
    return np.concatenate([a * 0.8, b])


def bramblewick(k, i):
    f = slide(0.12, 150 * k, 132 * k)
    vowel = [((480, 420, 560)[i], 130, 1), (900, 160, 0.45), (2300, 300, 0.08)]
    return mouth(f, vowel, tilt=0.7) * env(0.12, 0.012, 0.09)


def hazel(k, i):
    n = int(0.105 * SR)
    f = 370 * k * (1 + 0.035 * np.sin(PI2 * 19 * np.arange(n) / SR + i))
    return harmonics(f, [1, 0.45, 0.2, 0.07]) * env(0.105, 0.014, 0.08)


def spindle(k, i):
    """A plucked string: a short burst of noise going round a delay line that dulls it."""
    n, period = int(0.12 * SR), int(SR / (330 * k))
    line = np.random.default_rng(7 + i).uniform(-1, 1, period)
    out = np.empty(n)
    for j in range(n):
        out[j] = line[j % period]
        line[j % period] = 0.985 * 0.5 * (line[j % period] + line[(j + 1) % period])
    return out * env(0.12, 0.001, 0.06)


def marlow(k, i):
    f = slide(0.13, 215 * k, 300 * k, 1.8)
    return harmonics(f, [1, 0.5, 0.22, 0.1, 0.04]) * env(0.13, 0.016, 0.08)


VOICES = [
    ("Puff", puff),
    ("Launchmaster Pip", pip),
    ("Coach Boing", boing),
    ("Wendell", wendell),
    ("Tally", tally),
    ("Professor Bramblewick", bramblewick),
    ("Hazel Burr", hazel),
    ("Spindle", spindle),
    ("Marlow", marlow),
]


def even(x):
    """The same loudness for all, as an ear hears it: A-weighted, over a fixed 0.1 s."""
    x = x - x.mean()
    spec = np.fft.rfft(x, 8192 * 2)
    f2 = np.fft.rfftfreq(8192 * 2, 1 / SR) ** 2
    a = 12194**2 * f2**2 / ((f2 + 20.6**2) * np.sqrt((f2 + 107.7**2) * (f2 + 737.9**2)) * (f2 + 12194**2)) * 1.259
    heard = np.fft.irfft(spec * a)
    return x * 0.13 / np.sqrt((heard**2).sum() / (0.1 * SR))


def limit(x):
    """Rounds off peaks over 0.6 instead of clipping them."""
    over = np.abs(x) > 0.6
    y = x.copy()
    y[over] = np.sign(x[over]) * (0.6 + 0.35 * np.tanh((np.abs(x[over]) - 0.6) / 0.35))
    return y


def save(path, x):
    wav = path.with_suffix(".wav")
    with wave.open(str(wav), "wb") as w:
        w.setparams((1, 2, SR, 0, "NONE", ""))
        w.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(wav), "-q:a", "6", str(path)], check=True)
    wav.unlink()


# --- Preview: the same timing as NpcDialogue and NpcVoice --------------------------------------------


def number(text, key):
    return float(re.search(rf"{key} = ([\d.]+)", text).group(1))


def preview(clips):
    src = pathlib.Path(__file__).resolve().parents[2] / "src/shared"
    guide, config = (src / "GuideConfig.luau").read_text(), (src / "VoiceConfig.luau").read_text()
    speed = number(guide, "LettersPerSecond")
    long, short = number(guide, "PauseLong"), number(guide, "PauseShort")
    rng, parts = np.random.default_rng(3), []
    for slot, (name, _) in enumerate(VOICES):
        row = re.search(rf'{re.escape(name)}"?\]? = {{(.*?)}}', config).group(1)
        v = {k: number(row, k) for k in ("slot", "pitch", "vary", "every", "pace")}
        assert v["slot"] == slot, name
        if name == "Puff":
            line = re.search(r'"(Hi, I\'m Puff!.*?)"', guide).group(1)
        else:
            line = re.search(rf'name = "{re.escape(name)}",.*?hello = "(.*?)"', guide, re.S).group(1)
        out, t, spoken, last = np.zeros(SR * 12), 0.0, 0, -1
        for j, c in enumerate(line):
            if c.isalnum():
                if spoken % v["every"] == 0:
                    clip = int(rng.integers(CLIPS))
                    clip = (clip + 1) % CLIPS if clip == last else clip
                    last = clip
                    x = clips[slot][clip]
                    rate = v["pitch"] * (1 + rng.uniform(-1, 1) * v["vary"])
                    x = np.interp(np.arange(0, len(x) - 1, rate), np.arange(len(x)), x)
                    a = int(t * SR)
                    out[a : a + len(x)] += x
                spoken += 1
            t += 1 / (speed * v["pace"])
            if line[j + 1 : j + 2] == " ":
                t += long if c in ".!?" else short if c in ",:;" else 0
        print(f"{name:22} {t:4.1f} s  {line}")
        parts.append(out[: int((t + 0.9) * SR)])
    return np.concatenate(parts)


if __name__ == "__main__":
    out = pathlib.Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    clips = [[limit(even(make(k, i))) for i, k in enumerate(STEPS)] for _, make in VOICES]
    sheet = np.zeros(int(SR * SLOT) * CLIPS * len(VOICES))
    for s, row in enumerate(clips):
        for i, x in enumerate(row):
            a = int(SR * SLOT) * (s * CLIPS + i) + SR // 100  # a breath, so none loses its start
            sheet[a : a + len(x)] = x
    save(out / "npc-voices.ogg", sheet)
    save(out / "npc-voices-preview.mp3", limit(preview(clips)))
