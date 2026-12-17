"""Trim, fade, normalize and export the chosen ElevenLabs takes (PHASE10 "Asset còn thiếu" 1-5) as FLAC for Roblox.

Usage: python process.py <folder of takes as <name>_<n>.mp3> <output folder>; FFMPEG names the ffmpeg binary.
"""
import subprocess, sys, os, wave
import numpy as np

FF = os.environ.get("FFMPEG", "ffmpeg")
SR = 44100
TAKES, OUT = sys.argv[1], sys.argv[2]


def load(name, channels=1, af=None):
    filters = ["-af", af] if af else []
    raw = subprocess.run([FF, "-v", "error", "-i", os.path.join(TAKES, name + ".mp3"), *filters, "-ac", str(channels),
                          "-ar", str(SR), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    return np.frombuffer(raw, dtype=np.float32).reshape(-1, channels).copy()


def save(x, name):
    path = os.path.join(OUT, name + ".flac")
    # this ffmpeg build drops the last partial FLAC frame when it reads raw audio from a pipe: go through a WAV file
    tmp = os.path.join(TAKES, name + ".tmp.wav")
    with wave.open(tmp, "wb") as w:
        w.setnchannels(x.shape[1])
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())
    subprocess.run([FF, "-v", "error", "-y", "-i", tmp, "-c:a", "flac", path], check=True)
    os.remove(tmp)
    print(f"{name:22s} {len(x) / SR:6.2f}s peak={20 * np.log10(np.abs(x).max()):5.1f}dB "
          f"rms={20 * np.log10(np.sqrt(np.mean(x ** 2))):6.1f}dB ch={x.shape[1]}")


def trim_head(x, keep=0.005, thr_db=-50):
    level = np.abs(x).max(axis=1)
    above = np.nonzero(level > level.max() * 10 ** (thr_db / 20))[0]
    start = max(0, above[0] - int(SR * keep)) if len(above) else 0
    return x[start:]


def trim_tail(x, thr_db=-60):
    level = np.abs(x).max(axis=1)
    above = np.nonzero(level > level.max() * 10 ** (thr_db / 20))[0]
    return x[: above[-1] + 1] if len(above) else x


def fade_out(x, seconds):
    n = min(len(x), int(SR * seconds))
    x[-n:] *= np.linspace(1, 0, n)[:, None] ** 2
    return x


def fade_in(x, seconds):
    n = min(len(x), int(SR * seconds))
    x[:n] *= np.linspace(0, 1, n)[:, None]
    return x


def peak(x, db):
    return x * (10 ** (db / 20) / np.abs(x).max())


def cap(x, seconds):
    return x[: int(SR * seconds)]


def pitch(x, semitones):
    # like PlaybackSpeed: a lower note also rings longer, as a slower music box comb would
    ratio = 2 ** (semitones / 12)
    n = int(len(x) / ratio)
    src = np.arange(n) * ratio
    return np.stack([np.interp(src, np.arange(len(x)), x[:, c]) for c in range(x.shape[1])], axis=1)


def one_shot(x, longest, db=-3.0, rms_db=None):
    x = trim_tail(trim_head(x))
    x = cap(x, longest)
    x = peak(fade_in(fade_out(x, 0.12), 0.002), db)
    if rms_db is not None:  # the Music Box set: as loud as each other, never over -1 dB
        gain = 10 ** (rms_db / 20) / np.sqrt(np.mean(x ** 2))
        x = x * min(gain, 10 ** (-1 / 20) / np.abs(x).max())
    return x


os.makedirs(OUT, exist_ok=True)

# 1 knock: one soft hit, quieter than the game's cues.
save(one_shot(load("knock_1"), 0.6, -6.0), "knock")

# 2 whisper: Yuki (a library Japanese ASMR voice) whispering one flowing line, to be heard, not understood:
# 静か… こうしていると、時間がゆっくり流れていくみたい。音を消してくれて、ありがとう。もう少しだけ、ここにいてもいいかな… またあとでね。
# Low rumble cut, then silence so the goodbye rests before the loop starts again. Both ends are silent: no seam.
x = trim_tail(trim_head(load("yukiline_3", 2, "highpass=f=90"), keep=0.05), thr_db=-50)
x = fade_in(fade_out(x, 0.3), 0.05)
save(peak(np.concatenate([x, np.zeros((int(SR * 16.0) - len(x), 2), dtype=np.float32)]), -6.0), "whisper")

# 3 wind: ElevenLabs made it seamless; keep every sample (no fades), only raise the level.
x = load("wind_1", 2)
save(peak(x, -6.0), "wind")

# 4 ending music box: lead-in trimmed to 0.3 s, soft tail.
x = load("ending_2", 2)
x = trim_tail(trim_head(x, keep=0.3), thr_db=-55)
save(peak(fade_in(fade_out(x, 2.5), 0.05), -1.0), "ending_musicbox")

# 5 Music Box set. pick's note is the set's voice: place and invalid are made from it so the timbre matches.
note = trim_tail(trim_head(load("pick_1")))
save(one_shot(note, 1.2, rms_db=-22), "musicbox_pick")
place = pitch(note, -5)
save(one_shot(place, 1.2, rms_db=-22), "musicbox_place")
low, lower = pitch(note, -8), pitch(note, -11.6)  # a sixth and a slightly flat octave down: a sad little fall
gap = int(SR * 0.16)
invalid = np.zeros((gap + len(lower), 1), dtype=np.float32)
invalid[: len(low)] += low[: len(invalid)] * np.linspace(1, 0.3, min(len(low), len(invalid)))[:, None]
invalid[gap:] += lower
save(one_shot(invalid, 1.2, rms_db=-22), "musicbox_invalid")
save(one_shot(load("rotate_1"), 0.6, -6.0, rms_db=-26), "musicbox_rotate")
save(one_shot(load("clear_2"), 1.2, rms_db=-22), "musicbox_clear")
save(one_shot(load("combo_2"), 1.2, rms_db=-22), "musicbox_combo")
save(one_shot(load("boardClear_2"), 1.45, rms_db=-22), "musicbox_boardClear")
