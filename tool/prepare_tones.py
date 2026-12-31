# -*- coding: utf-8 -*-
"""Prepare the Steinway B, Knight upright and TX81Z FM Piano voices.

Source: Versilian Community Sample Library (VCSL), CC0 1.0
  https://github.com/sgossner/VCSL

Usage (from the project root):
    python tool/prepare_tones.py                 # download missing sources, build, verify
    python tool/prepare_tones.py download        # only fetch raw samples into tool/sources/<bank>/
    python tool/prepare_tones.py build           # only render assets/sounds/<bank>/*.wav
    python tool/prepare_tones.py verify          # only check the rendered files

Output: 37 WAV per bank named c3.wav .. c6.wav (same convention as the Kawai voice),
44.1 kHz / 16-bit / stereo PCM, 3.2 s, 3 ms fade-in, 300 ms cosine fade-out,
one common gain per bank so the loudest sample peaks at ~0.90.

The processing pipeline mirrors tool/prepare_samples.py (the Kawai voice):
onset detection -> FFT resampling to the target pitch -> 3.2 s cut -> fades ->
per-bank peak normalisation.
"""
import argparse
import concurrent.futures
import math
import os
import sys
import time
import urllib.parse
import urllib.request
import wave

import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SR = 44100
TARGET_START, TARGET_END = 48, 84          # C3 .. C6 (MIDI)
DURATION = 3.2                              # seconds kept per note
PEAK = 0.90                                 # common per-bank peak after gain
FADE_IN, FADE_OUT = 0.003, 0.30             # seconds
ONSET_FLOOR = 0.006                         # absolute envelope floor (as in prepare_samples.py)
ONSET_REL = 0.02                            # ...or 2 % of the source peak, whichever is higher
ONSET_LEAD = 0.004                          # seconds kept before the detected onset

RAW_BASE = 'https://raw.githubusercontent.com/sgossner/VCSL/master/'
# raw.githubusercontent.com is not reachable from every network; the GitHub proxy
# below mirrors the same raw files byte for byte.  Override with VCSL_MIRROR=...
MIRRORS = [os.environ.get('VCSL_MIRROR', 'https://ghproxy.net/'), '']

NOTE_NAMES = ['C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#', 'A', 'A#', 'B']


def name_to_midi(n):
    import re
    mm = re.match(r'^([A-G]#?)(-?\d+)$', n)
    return NOTE_NAMES.index(mm.group(1)) + (int(mm.group(2)) + 1) * 12


def midi_to_file(m):
    return (NOTE_NAMES[m % 12].replace('#', 's') + str(m // 12 - 1)).lower() + '.wav'


def octave_range(prefix, lo, hi):
    return [f'{prefix}{o}' for o in range(lo, hi + 1)]


# Available source notes, taken from the VCSL repository listings (2026-12):
#   Steinway B  : C/D/E/F#/G# 1-7, A# 0-6        (3 velocity layers, using vl3)
#   Knight      : A/B -1..6, C# 0-7, D# 0-6, F 0-6, G 0-6  (2 velocity layers, using vl2)
#   TX81Z FM    : C 0-7, E 0-6, G# 0-6            (3 velocity layers, using vl3)
BANKS = {
    'steinway': {
        'display': 'Steinway B',
        'source_dir': 'Chordophones/Zithers/Grand Piano, Steinway B/Sus',
        'filename': 'JHPiano_Sus_Close_{note}_vl3_rr1.wav',
        'notes': (octave_range('C', 1, 7) + octave_range('D', 1, 7) + octave_range('E', 1, 7)
                  + octave_range('F#', 1, 7) + octave_range('G#', 1, 7) + octave_range('A#', 0, 6)),
        'max_shift': 1,
    },
    'knight': {
        'display': 'Knight Upright',
        'source_dir': 'Chordophones/Zithers/Upright Piano, Knight/Sustains',
        'filename': 'Player_vl2_rr1_{note}.wav',
        'notes': (octave_range('A', -1, 6) + octave_range('B', -1, 6) + octave_range('C#', 0, 7)
                  + octave_range('D#', 0, 6) + octave_range('F', 0, 6) + octave_range('G', 0, 6)),
        'max_shift': 1,
    },
    'fm': {
        'display': 'TX81Z FM Piano',
        'source_dir': 'Electrophones/TX81Z/FM Piano',
        'filename': 'FMPiano_{note}_vl3.wav',
        'notes': octave_range('C', 0, 7) + octave_range('E', 0, 6) + octave_range('G#', 0, 6),
        'max_shift': 2,
    },
}


def source_path(bank, note):
    return os.path.join(ROOT, 'tool', 'sources', bank, BANKS[bank]['filename'].format(note=note))


def pick_source(target, available):
    'Nearest available source note; ties go to the lower note (same rule as prepare_samples.py).'
    return min(available, key=lambda k: (abs(k - target), k))


def target_mapping(bank, available):
    'Returns {target_midi: (source_midi, shift)} for C3..C6.'
    out = {}
    for m in range(TARGET_START, TARGET_END + 1):
        s = pick_source(m, available)
        out[m] = (s, m - s)
    return out


def needed_sources(bank):
    available = [name_to_midi(n) for n in BANKS[bank]['notes']]
    mapping = target_mapping(bank, available)
    return sorted({s for s, _ in mapping.values()})


def _download_one(url, dest):
    req = urllib.request.Request(url, headers={'User-Agent': 'Mozilla/5.0 (piano_app tone-prep)'})
    with urllib.request.urlopen(req, timeout=120) as r:
        data = r.read()
    if len(data) < 20000 or data[:4] != b'RIFF':
        raise RuntimeError(f'unexpected payload ({len(data)} bytes)')
    with open(dest, 'wb') as f:
        f.write(data)
    return len(data)


def download_source(bank, note):
    dest = source_path(bank, note)
    if os.path.exists(dest) and os.path.getsize(dest) > 20000:
        return (note, os.path.getsize(dest), 'cached')
    filename = BANKS[bank]['filename'].format(note=note)
    rel = BANKS[bank]['source_dir'] + '/' + filename
    tail = urllib.parse.quote(rel)  # encodes spaces, '#' etc.
    err = ''
    for prefix in MIRRORS:
        for attempt in range(3):
            try:
                size = _download_one(prefix + RAW_BASE + tail, dest)
                return (note, size, 'ok' if prefix else 'ok-direct')
            except Exception as e:  # noqa: BLE001 - report and try the next mirror
                err = f'{type(e).__name__}: {e}'
                time.sleep(1.5 * (attempt + 1))
    return (note, 0, 'FAIL ' + err)


def download(banks):
    # Only fetch the notes actually needed for C3-C6; the rest stay in the repo.
    jobs = []
    for bank in banks:
        os.makedirs(os.path.join(ROOT, 'tool', 'sources', bank), exist_ok=True)
        needed = set(needed_sources(bank))
        jobs += [(bank, n) for n in BANKS[bank]['notes'] if name_to_midi(n) in needed]
    jobs = sorted(jobs)
    failures = 0
    with concurrent.futures.ThreadPoolExecutor(max_workers=5) as ex:
        for bank, note, size, status in ex.map(lambda j: (j[0], *download_source(*j)), jobs):
            if status.startswith('FAIL'):
                failures += 1
            print(f'  [{bank:8}] {note:4} {size / 1048576:6.2f} MB  {status}')
    print(f'download: {len(jobs)} files requested, {failures} failed')
    return failures == 0


# ---------------------------------------------------------------- audio I/O --

def read_wav(path):
    'Read a PCM WAV (8/16/24/32-bit, mono or stereo) as float32 stereo [-1, 1).'
    with wave.open(path, 'rb') as w:
        ch, sw, sr, n = w.getnchannels(), w.getsampwidth(), w.getframerate(), w.getnframes()
        raw = w.readframes(n)
    if sw == 2:
        x = np.frombuffer(raw, dtype='<i2').astype(np.float32) / 32768.0
    elif sw == 3:
        b = np.frombuffer(raw, dtype=np.uint8).reshape(-1, 3).astype(np.int32)
        v = b[:, 0] | (b[:, 1] << 8) | (b[:, 2] << 16)
        v = np.where(v >= 0x800000, v - 0x1000000, v)
        x = v.astype(np.float32) / 8388608.0
    elif sw == 1:
        x = (np.frombuffer(raw, dtype=np.uint8).astype(np.float32) - 128.0) / 128.0
    elif sw == 4:
        x = np.frombuffer(raw, dtype='<i4').astype(np.float32) / 2147483648.0
    else:
        raise RuntimeError(f'unsupported sample width {sw}: {path}')
    x = x.reshape(-1, ch)
    if ch == 1:
        x = np.repeat(x, 2, axis=1)
    elif ch > 2:
        x = x[:, :2]
    if sr != SR:
        raise RuntimeError(f'unexpected sample rate {sr}: {path}')
    return np.ascontiguousarray(x, dtype=np.float32)


def write_wav(path, x):
    x = np.clip(x, -1.0, 1.0)
    pcm = (x * 32767.0).astype('<i2')
    with wave.open(path, 'wb') as w:
        w.setnchannels(x.shape[1])
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())


def resample_fft(x, ratio):
    'FFT resampling by a frequency ratio (ratio > 1 = higher pitch / fewer frames).'
    n = x.shape[0]
    m = max(1, int(round(n / ratio)))
    X = np.fft.rfft(x, axis=0)
    Y = np.zeros((m // 2 + 1, x.shape[1]), dtype=np.complex128)
    k = min(X.shape[0], Y.shape[0])
    Y[:k] = X[:k]
    y = np.fft.irfft(Y, n=m, axis=0) * (m / n)
    return y.astype(np.float32)


def detect_onset(x):
    env = np.max(np.abs(x), axis=1)
    peak = float(env.max())
    th = max(ONSET_FLOOR, ONSET_REL * peak)
    idx = int(np.argmax(env > th))
    return max(0, idx - int(ONSET_LEAD * SR))


def render_note(x, ratio):
    'Onset trim, resample to target pitch, cut to 3.2 s, apply fades.'
    start = detect_onset(x)
    need = int(math.ceil((DURATION + 0.05) * SR * ratio))  # margin so FFT edges stay outside the cut
    y = resample_fft(x[start:start + need], ratio)
    n = int(round(DURATION * SR))
    # If a source ran out before 3.2 s the note is simply shorter; verify() flags it.
    y = y[:n].copy()
    fi = int(FADE_IN * SR)
    fo = int(FADE_OUT * SR)
    if len(y) > fi:
        y[:fi] *= np.linspace(0.0, 1.0, fi, dtype=np.float32)[:, None]
    if len(y) > fo:
        y[-fo:] *= (0.5 + 0.5 * np.cos(np.linspace(0.0, math.pi, fo, dtype=np.float32)))[:, None]
    return y


def build(banks):
    for bank in banks:
        spec = BANKS[bank]
        # Only files actually present locally can be used; a missing sample falls
        # back to the next-nearest available note and is reported below.
        present = {}
        for n in spec['notes']:
            p = source_path(bank, n)
            if os.path.exists(p) and os.path.getsize(p) > 20000:
                present[name_to_midi(n)] = n
        if not present:
            print(f'[{bank}] no source samples found - run: python tool/prepare_tones.py download')
            continue
        mapping = target_mapping(bank, sorted(present))
        cache = {}
        out_dir = os.path.join(ROOT, 'assets', 'sounds', bank)
        os.makedirs(out_dir, exist_ok=True)
        rendered = {}
        for m in range(TARGET_START, TARGET_END + 1):
            s, shift = mapping[m]
            if s not in cache:
                cache[s] = read_wav(source_path(bank, present[s]))
            ratio = 2.0 ** ((m - s) / 12.0)
            rendered[m] = render_note(cache[s], ratio)
        peak = max(float(np.max(np.abs(y))) for y in rendered.values())
        gain = PEAK / peak
        total = 0
        print(f'[{bank}] {spec["display"]}: max raw peak={peak:.4f}, common gain={gain:.2f} ({20 * math.log10(gain):+.1f} dB)')
        for m in range(TARGET_START, TARGET_END + 1):
            s, shift = mapping[m]
            y = rendered[m] * gain
            path = os.path.join(out_dir, midi_to_file(m))
            write_wav(path, y)
            total += os.path.getsize(path)
        for m in (TARGET_START, TARGET_END):
            s, shift = mapping[m]
            print(f'  {midi_to_file(m)} <- {present[s]} (shift {shift:+d} st)')
        # Mapping summary / fallbacks / out-of-range shifts.
        shifts = sorted({v[1] for v in mapping.values()})
        over = [f'{midi_to_file(m)}<-{present[s]}' for m, (s, sh) in mapping.items() if abs(sh) > spec['max_shift']]
        print(f'  shifts used: {shifts}; files={len(rendered)}, total={total / 1048576:.2f} MB'
              + (f'; OUT-OF-RANGE: {", ".join(over)}' if over else ''))
        if len(present) < len(spec['notes']):
            missing = [n for n in spec['notes'] if name_to_midi(n) not in present]
            print(f'  note: {len(missing)} repo source notes not downloaded (unused for C3-C6): {", ".join(missing)}')


# ------------------------------------------------------------------ verify --

def verify(banks):
    ok = True
    for bank in banks:
        out_dir = os.path.join(ROOT, 'assets', 'sounds', bank)
        expected = [midi_to_file(m) for m in range(TARGET_START, TARGET_END + 1)]
        got = sorted(f for f in os.listdir(out_dir) if f.lower().endswith('.wav')) if os.path.isdir(out_dir) else []
        missing = [f for f in expected if f not in got]
        extra = [f for f in got if f not in expected]
        if missing or extra:
            ok = False
        total = 0
        peaks = []
        durs = []
        bad = []
        for name in expected:
            p = os.path.join(out_dir, name)
            if not os.path.exists(p):
                continue
            size = os.path.getsize(p)
            total += size
            try:
                with wave.open(p, 'rb') as w:
                    ch, sw, sr, n = w.getnchannels(), w.getsampwidth(), w.getframerate(), w.getnframes()
                    raw = w.readframes(n)
                x = np.frombuffer(raw, dtype='<i2').astype(np.float32) / 32768.0
                peak = float(np.abs(x).max()) if len(x) else 0.0
                rms = float(np.sqrt((x ** 2).mean())) if len(x) else 0.0
                dur = n / sr
                peaks.append(peak)
                durs.append(dur)
                problems = []
                if ch != 2: problems.append(f'ch={ch}')
                if sw != 2: problems.append(f'bits={sw * 8}')
                if sr != SR: problems.append(f'sr={sr}')
                if abs(dur - DURATION) > 0.02: problems.append(f'dur={dur:.3f}')
                if peak < 0.05 or rms < 0.005: problems.append(f'silent(peak={peak:.3f},rms={rms:.4f})')
                if size < 100000: problems.append(f'size={size}')
                if problems:
                    bad.append(f'{name}: ' + ', '.join(problems))
            except Exception as e:  # noqa: BLE001
                bad.append(f'{name}: unreadable ({e})')
        print(f'[{bank}] files={len(got)}/{len(expected)} total={total / 1048576:.2f} MB '
              f'peak=[{min(peaks):.3f},{max(peaks):.3f}] duration=[{min(durs):.3f},{max(durs):.3f}]s')
        if missing: print('  MISSING:', ', '.join(missing))
        if extra: print('  EXTRA:', ', '.join(extra))
        for b in bad: print('  BAD:', b)
        if missing or extra or bad:
            ok = False
    print('verify:', 'OK' if ok else 'FAILED')
    return ok


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('stage', nargs='?', default='all', choices=['all', 'download', 'build', 'verify'])
    ap.add_argument('--banks', default='steinway,knight,fm', help='comma separated subset of banks')
    args = ap.parse_args(argv)
    banks = [b.strip() for b in args.banks.split(',') if b.strip()]
    for b in banks:
        if b not in BANKS:
            ap.error(f'unknown bank {b!r}; choose from {list(BANKS)}')
    ok = True
    if args.stage in ('all', 'download'):
        ok = download(banks) and ok
    if args.stage in ('all', 'build') and ok:
        build(banks)
    if args.stage in ('all', 'verify') and ok:
        ok = verify(banks) and ok
    return 0 if ok else 1


if __name__ == '__main__':
    sys.exit(main())
