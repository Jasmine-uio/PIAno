import wave, io, math
import numpy as np
SR = 44100
def write(path, x):
    x = np.clip(x, -1.0, 1.0)
    pcm = (x * 32767.0).astype('<i2')
    w = wave.open(path, 'wb'); w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(pcm.tobytes()); w.close()
def click(freqs, dur, decay, gain=0.85):
    t = np.arange(int(SR * dur), dtype=np.float64) / SR
    env = np.exp(-t / decay)
    x = sum(a * np.sin(2 * math.pi * f * t) for f, a in freqs) * env
    # 1 ms attack and 8 ms release to avoid pops
    fi = int(0.001 * SR); fo = int(0.008 * SR)
    x[:fi] *= np.linspace(0, 1, fi)
    x[-fo:] *= np.linspace(1, 0, fo)
    x *= gain / max(1e-9, float(np.max(np.abs(x))))
    return x
write(r'D:\workplace\piano_app\assets\sounds\metronome\click.wav', click([(1200, 1.0), (2400, 0.35), (3600, 0.15)], 0.08, 0.016, 0.7))
write(r'D:\workplace\piano_app\assets\sounds\metronome\accent.wav', click([(1600, 1.0), (3200, 0.35), (800, 0.35)], 0.10, 0.022, 0.85))
print('metronome clicks written')
