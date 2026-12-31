import os, wave, math
import numpy as np

SR = 44100
ROOT = r'D:\workplace\piano_app'
SRC = os.path.join(ROOT, 'tool', 'sources', 'kawai')
OUT = os.path.join(ROOT, 'assets', 'sounds')
os.makedirs(OUT, exist_ok=True)

NOTE_NAMES = ['C','C#','D','D#','E','F','F#','G','G#','A','A#','B']
def midi_to_name(m):
    return NOTE_NAMES[m % 12] + str(m // 12 - 1)
def midi_to_file(m):
    return (NOTE_NAMES[m % 12].replace('#','s') + str(m // 12 - 1)).lower() + '.wav'
def name_to_midi(n):
    import re
    mm = re.match(r'^([A-G]#?)(-?\d+)$', n)
    base = ['C','C#','D','D#','E','F','F#','G','G#','A','A#','B'].index(mm.group(1))
    return base + (int(mm.group(2)) + 1) * 12

SOURCE_NOTES = ['C3','D3','E3','F#3','G#3','A#3','C4','D4','E4','F#4','G#4','A#4','C5','D#5','F#5','A5','C6']
TARGET_START, TARGET_END = 48, 84  # C3..C6

def read_wav(path):
    w = wave.open(path, 'rb')
    ch, sw, sr, n = w.getnchannels(), w.getsampwidth(), w.getframerate(), w.getnframes()
    raw = w.readframes(n)
    w.close()
    if sw != 2 or sr != SR:
        raise RuntimeError(f'unexpected format {path}: sw={sw} sr={sr}')
    x = np.frombuffer(raw, dtype='<i2').astype(np.float32) / 32768.0
    return x.reshape(-1, ch)

def write_wav(path, x):
    x = np.clip(x, -1.0, 1.0)
    pcm = (x * 32767.0).astype('<i2')
    w = wave.open(path, 'wb')
    w.setnchannels(x.shape[1]); w.setsampwidth(2); w.setframerate(SR)
    w.writeframes(pcm.tobytes()); w.close()

def resample_fft(x, ratio):
    n = x.shape[0]
    m = max(1, int(round(n / ratio)))
    X = np.fft.rfft(x, axis=0)
    Y = np.zeros((m // 2 + 1, x.shape[1]), dtype=np.complex128)
    k = min(X.shape[0], Y.shape[0])
    Y[:k] = X[:k]
    y = np.fft.irfft(Y, n=m, axis=0) * (m / n)
    return y.astype(np.float32)

src = {}
for note in SOURCE_NOTES:
    name = f'GPiano_sus_{note}_v3_rr1_Player.wav'
    src[name_to_midi(note)] = read_wav(os.path.join(SRC, name))

out = {}
for m in range(TARGET_START, TARGET_END + 1):
    s = min(src.keys(), key=lambda k: (abs(k - m), k))
    ratio = 2.0 ** ((m - s) / 12.0)
    x = src[s]
    env = np.max(np.abs(x), axis=1)
    onset = int(np.argmax(env > 0.006))
    start = max(0, onset - int(0.004 * SR))
    x = x[start:]
    y = resample_fft(x, ratio)
    n = min(len(y), int(3.2 * SR))
    y = y[:n].copy()
    fi = int(0.003 * SR); fo = int(0.30 * SR)
    if len(y) > fi:
        y[:fi] *= np.linspace(0.0, 1.0, fi, dtype=np.float32)[:, None]
    if len(y) > fo:
        y[-fo:] *= (0.5 + 0.5 * np.cos(np.linspace(0.0, math.pi, fo, dtype=np.float32)))[:, None]
    out[m] = y

peak = max(float(np.max(np.abs(y))) for y in out.values())
gain = 0.90 / peak
print(f'max raw peak={peak:.4f} common gain={gain:.2f} ({20*math.log10(gain):.1f} dB)')
total = 0
for m in range(TARGET_START, TARGET_END + 1):
    y = out[m] * gain
    p = os.path.join(OUT, midi_to_file(m))
    write_wav(p, y)
    total += os.path.getsize(p)
    if m in (48, 60, 72, 84):
        print(f'{midi_to_name(m):4} <- src {midi_to_name(min(src.keys(), key=lambda k: (abs(k-m), k)))}  peak={np.max(np.abs(y)):.3f} size={os.path.getsize(p)//1024}KB')
print('files:', TARGET_END - TARGET_START + 1, 'total MB:', round(total / 1024 / 1024, 1))

