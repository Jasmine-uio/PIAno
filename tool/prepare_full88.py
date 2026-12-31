# -*- coding: utf-8 -*-
"""Prepare the full 88-key (A0-C8) voices for all four tones (staging copy).

Source: Versilian Community Sample Library (VCSL), CC0 1.0
  https://github.com/sgossner/VCSL

Usage (from the project root):
    python tool/prepare_full88.py                 # download missing sources, build, verify
    python tool/prepare_full88.py download        # only fetch raw samples into tool/sources_full88/<bank>/
    python tool/prepare_full88.py build           # only render assets/sounds_full88/<bank>/*.wav
    python tool/prepare_full88.py verify          # only check format / length / level / silence
    python tool/prepare_full88.py all --banks kawai,steinway,knight,fm

Output: 88 WAV per tone named a0.wav .. c8.wav (A0 = MIDI 21 .. C8 = MIDI 108),
44.1 kHz / 16-bit / MONO PCM, 2.6 s, 3 ms linear fade-in, 300 ms cosine fade-out,
one common gain per tone so the loudest sample peaks at 0.90.

Mapping rule: every target pitch A0..C8 uses the NEAREST source note by real
sounding pitch (ties go to the lower note), based on every v3/vl3/vl2 note in
the VCSL repository.  Real pitch is not always the file label:

  * Kawai: VCSL file names are one octave BELOW the sounding pitch
    (measured: C3 = 261.6 Hz = C4, C6 = 2093 Hz = C7, C7 = 4186 Hz = C8).
    The lowest file is the exception: 'A#-1' actually sounds at A0 (about
    27.5 Hz; harmonics 82.0/109.3/137.3/164.7/192.7 Hz), so it is the A0
    source itself.  -> octave_offset = +12, override A#-1 -> MIDI 21.
  * Knight: VCSL file names are one octave BELOW the sounding pitch
    (measured: A-1 = 27.5 Hz = A0, B-1 = 30.9 Hz = B0, C#3 = 277.4 Hz = C4,
    C7 = 4186 Hz = C8; the repo's PitchValueConversionChart maps tag 000..044
    to keys 21,23,..,107,108).  -> octave_offset = +12.
  * Steinway B and TX81Z: file names sound at the labelled pitch
    (measured: C3 = 131 Hz, A#0 = 29.1 Hz, C6 = 1046 Hz, C7 = 2093 Hz).
    -> octave_offset = 0.

The old 37-file sets in assets/sounds/ are NOT touched by this script.
Note: the old Kawai/Knight 37-file sets are one octave high (their file labels
were used as pitches); the full88 sets are pitched by real pitch, which fixes
that offset for the new 88-key mode.
"""
import argparse
import concurrent.futures
import json
import math
import os
import re
import sys
import time
import urllib.parse
import urllib.request
import wave

import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SR = 44100
TARGET_START, TARGET_END = 21, 108          # A0 .. C8 (MIDI)
DURATION = 2.6                              # seconds kept per note
PEAK = 0.90                                 # common per-tone peak after gain
FADE_IN, FADE_OUT = 0.003, 0.30             # seconds
ONSET_FLOOR = 0.006                         # absolute envelope floor
ONSET_REL = 0.02                            # ...or 2 % of the source peak
ONSET_LEAD = 0.004                          # seconds kept before the detected onset

OUT_ROOT = os.path.join(ROOT, 'assets', 'sounds_full88')
SRC_ROOT = os.path.join(ROOT, 'tool', 'sources_full88')
LEGACY_SRC_ROOT = os.path.join(ROOT, 'tool', 'sources')   # read-only cache of the old downloads
MAPPING_JSON = os.path.join(SRC_ROOT, 'mapping_full88.json')

RAW_BASE = 'https://raw.githubusercontent.com/sgossner/VCSL/master/'
_MIRROR_ENV = os.environ.get('VCSL_MIRROR')
# raw.githubusercontent.com works directly from most networks; ghproxy.net mirrors the
# same raw files byte for byte when it does not.  Set VCSL_MIRROR (e.g. to
# 'https://ghproxy.net/') to force a single mirror.
MIRRORS = [_MIRROR_ENV] if _MIRROR_ENV is not None else ['', 'https://ghproxy.net/']

NOTE_NAMES = ['C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#', 'A', 'A#', 'B']


def octave_range(prefix, lo, hi):
    return [f'{prefix}{o}' for o in range(lo, hi + 1)]


# Source notes actually present in the VCSL repository (v3 / vl3 / vl2 layer only),
# taken from the GitHub tree listing saved in tool/sources_full88/vcsl_tree.json.
BANKS = {
    'kawai': {
        'display': 'Kawai grand piano',
        'source_dir': 'Chordophones/Zithers/Grand Piano, Kawai/Sustains',
        'filename': 'GPiano_sus_{note}_v3_rr1_Player.wav',
        'velocity': 'v3',
        'octave_offset': 12,
        'midi_overrides': {'A#-1': 21},   # measured: this file sounds at A0, not A#0
        'notes': (['A#-1', 'A#2', 'A#3', 'A#4'] + ['A0', 'A1', 'A5', 'A6', 'B4']
                  + octave_range('C', 0, 7) + ['D#0', 'D#1', 'D#5', 'D#6', 'D2', 'D3', 'D4']
                  + ['E2', 'E3', 'E4'] + ['F#0', 'F#1', 'F#2', 'F#3', 'F#4', 'F#5', 'F#6']
                  + ['G#2', 'G#3', 'G#4']),   # no G6 at v3 (only v1/v2 in the repo)
        'design_max_shift': 1,
    },
    'steinway': {
        'display': 'Steinway B grand piano',
        'source_dir': 'Chordophones/Zithers/Grand Piano, Steinway B/Sus',
        'filename': 'JHPiano_Sus_Close_{note}_vl3_rr1.wav',
        'velocity': 'vl3 (Close)',
        'octave_offset': 0,
        'midi_overrides': {},
        'notes': (octave_range('C', 1, 7) + octave_range('D', 1, 7) + octave_range('E', 1, 7)
                  + octave_range('F#', 1, 7) + octave_range('G#', 1, 7) + octave_range('A#', 0, 6)),
        'design_max_shift': 4,
    },
    'knight': {
        'display': 'Knight upright piano',
        'source_dir': 'Chordophones/Zithers/Upright Piano, Knight/Sustains',
        'filename': 'Player_vl2_rr1_{note}.wav',
        'velocity': 'vl2',
        'octave_offset': 12,
        'midi_overrides': {},
        # note: the repo has C7 (not C#7) as the top note; A/B run -1..6, C#/D#/F/G 0..6.
        'notes': (octave_range('A', -1, 6) + octave_range('B', -1, 6) + octave_range('C#', 0, 6)
                  + ['C7'] + octave_range('D#', 0, 6) + octave_range('F', 0, 6) + octave_range('G', 0, 6)),
        'design_max_shift': 1,
    },
    'fm': {
        'display': 'TX81Z FM piano',
        'source_dir': 'Electrophones/TX81Z/FM Piano',
        'filename': 'FMPiano_{note}_vl3.wav',
        'velocity': 'vl3',
        'octave_offset': 0,
        'midi_overrides': {},
        'notes': octave_range('C', 0, 7) + octave_range('E', 0, 6) + octave_range('G#', 0, 6),
        'design_max_shift': 12,
    },
}


def name_to_midi(n):
    mm = re.match(r'^([A-G]#?)(-?\d+)$', n)
    return NOTE_NAMES.index(mm.group(1)) + (int(mm.group(2)) + 1) * 12


def midi_to_name(m):
    return NOTE_NAMES[m % 12] + str(m // 12 - 1)


def midi_to_file(m):
    return (NOTE_NAMES[m % 12].replace('#', 's') + str(m // 12 - 1)).lower() + '.wav'


def source_midi(bank, note):
    'Real (sounding) MIDI pitch of a VCSL source note.'
    spec = BANKS[bank]
    if note in spec['midi_overrides']:
        return spec['midi_overrides'][note]
    return name_to_midi(note) + spec['octave_offset']


def bank_sources(bank):
    'Returns {real_midi: vcsl_note_name} for every configured source note.'
    out = {}
    for n in BANKS[bank]['notes']:
        out[source_midi(bank, n)] = n
    return out


def pick_source(target, available):
    'Nearest available source note by real pitch; ties go to the lower note.'
    return min(available, key=lambda k: (abs(k - target), k))


def target_mapping(bank, available=None):
    'Returns {target_midi: (source_midi, shift)} for A0..C8 (shift = target - source).'
    if available is None:
        available = sorted(bank_sources(bank))
    out = {}
    for m in range(TARGET_START, TARGET_END + 1):
        s = pick_source(m, available)
        out[m] = (s, m - s)
    return out


def needed_sources(bank):
    return sorted({s for s, _ in target_mapping(bank).values()})


def source_path(bank, note):
    'Raw sample location: the full88 cache first, then the old read-only cache.'
    fn = BANKS[bank]['filename'].format(note=note)
    for root in (SRC_ROOT, LEGACY_SRC_ROOT):
        p = os.path.join(root, bank, fn)
        if os.path.exists(p) and os.path.getsize(p) > 20000:
            return p
    return None


# ------------------------------------------------------------------ download --

def _download_one(url, dest):
    req = urllib.request.Request(url, headers={'User-Agent': 'Mozilla/5.0 (piano_app full88 prep)'})
    with urllib.request.urlopen(req, timeout=180) as r:
        data = r.read()
    if len(data) < 20000 or data[:4] != b'RIFF':
        raise RuntimeError(f'unexpected payload ({len(data)} bytes)')
    os.makedirs(os.path.dirname(dest), exist_ok=True)
    tmp = dest + '.part'
    with open(tmp, 'wb') as f:
        f.write(data)
    os.replace(tmp, dest)
    return len(data)


def download_source(bank, note):
    dest = os.path.join(SRC_ROOT, bank, BANKS[bank]['filename'].format(note=note))
    if os.path.exists(dest) and os.path.getsize(dest) > 20000:
        return (note, os.path.getsize(dest), 'cached')
    legacy = source_path(bank, note)
    if legacy:
        return (note, os.path.getsize(legacy), 'cached-legacy')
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
                time.sleep(1.0 * (attempt + 1))
    return (note, 0, 'FAIL ' + err)


def download(banks):
    jobs = []
    for bank in banks:
        os.makedirs(os.path.join(SRC_ROOT, bank), exist_ok=True)
        needed = set(needed_sources(bank))
        jobs += [(bank, n) for n in BANKS[bank]['notes'] if source_midi(bank, n) in needed]
    jobs = sorted(jobs)
    failures = 0
    with concurrent.futures.ThreadPoolExecutor(max_workers=8) as ex:
        for bank, note, size, status in ex.map(lambda j: (j[0], *download_source(*j)), jobs):
            if status.startswith('FAIL'):
                failures += 1
            print(f'  [{bank:8}] {note:4} {size / 1048576:6.2f} MB  {status}')
    print(f'download: {len(jobs)} files requested, {failures} failed')
    return failures == 0


# ---------------------------------------------------------------- audio I/O --

def read_wav(path):
    'Read a PCM WAV (8/16/24/32-bit, mono or stereo) as float32 (frames, channels) in [-1, 1).'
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
    if sr != SR:
        raise RuntimeError(f'unexpected sample rate {sr}: {path}')
    if ch > 2:
        x = x[:, :2]
    return np.ascontiguousarray(x, dtype=np.float32)


def to_mono(x):
    """Pick one channel for the mono output.

    VCSL stereo sources have spaced-pair L/R channels whose correlation ranges from
    -0.87 to +0.93 across the notes, so summing or averaging them would comb-filter
    or cancel many notes.  The channel with the higher RMS is used instead (FM
    sources are mono already).
    """
    if x.shape[1] == 1:
        return np.ascontiguousarray(x, dtype=np.float32)
    rms = np.sqrt(np.mean(x.astype(np.float64) ** 2, axis=0))
    ch = int(np.argmax(rms))
    return np.ascontiguousarray(x[:, ch:ch + 1], dtype=np.float32)


def write_wav(path, x):
    'Write float32 (frames, 1) as 44.1 kHz / 16-bit / mono PCM WAV.'
    x = np.clip(x, -1.0, 1.0)
    pcm = np.round(x * 32767.0).astype('<i2')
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
    'Onset trim, resample to the target pitch, cut to 2.6 s, apply fades.'
    start = detect_onset(x)
    need = int(math.ceil((DURATION + 0.05) * SR * ratio))  # margin so FFT edges stay outside the cut
    y = resample_fft(x[start:start + need], ratio)
    n = int(round(DURATION * SR))
    y = y[:n].copy()
    # A source shorter than 2.6 s * ratio simply yields a shorter note; verify() reports it.
    fi = int(FADE_IN * SR)
    fo = int(FADE_OUT * SR)
    if len(y) > fi:
        y[:fi] *= np.linspace(0.0, 1.0, fi, dtype=np.float32)[:, None]
    if len(y) > fo:
        y[-fo:] *= (0.5 + 0.5 * np.cos(np.linspace(0.0, math.pi, fo, dtype=np.float32)))[:, None]
    return y


# -------------------------------------------------------------------- build --

def build(banks):
    summary = {
        'generated_by': 'tool/prepare_full88.py',
        'spec': {
            'range': ['A0', 'C8'], 'midi': [TARGET_START, TARGET_END],
            'sample_rate': SR, 'bits': 16, 'channels': 1, 'duration_s': DURATION,
            'peak': PEAK, 'fade_in_s': FADE_IN, 'fade_out_s': FADE_OUT,
            'source': 'VCSL (Versilian Community Sample Library)', 'license': 'CC0 1.0',
        },
        'banks': {},
    }
    for bank in banks:
        spec = BANKS[bank]
        names = bank_sources(bank)          # {real_midi: vcsl note name}
        present = {m: n for m, n in names.items() if source_path(bank, n)}
        if not present:
            print(f'[{bank}] no source samples found - run: python tool/prepare_full88.py download')
            continue
        mapping = target_mapping(bank, sorted(present))
        out_dir = os.path.join(OUT_ROOT, bank)
        os.makedirs(out_dir, exist_ok=True)
        for f in os.listdir(out_dir):       # drop stale wav files from earlier builds
            if f.lower().endswith('.wav'):
                os.remove(os.path.join(out_dir, f))
        cache = {}
        rendered = {}
        for m in range(TARGET_START, TARGET_END + 1):
            s, shift = mapping[m]
            if s not in cache:
                cache[s] = to_mono(read_wav(source_path(bank, present[s])))
            ratio = 2.0 ** (shift / 12.0)
            rendered[m] = render_note(cache[s], ratio)
        peak = max(float(np.max(np.abs(y))) for y in rendered.values())
        gain = PEAK / peak
        rows = []
        total = 0
        for m in range(TARGET_START, TARGET_END + 1):
            s, shift = mapping[m]
            y = rendered[m] * gain
            path = os.path.join(out_dir, midi_to_file(m))
            write_wav(path, y)
            total += os.path.getsize(path)
            rows.append({'file': midi_to_file(m), 'midi': m, 'note': midi_to_name(m),
                         'source_note': present[s], 'source_midi': s, 'shift': shift,
                         'frames': int(len(rendered[m])), 'duration_s': round(len(rendered[m]) / SR, 4)})
        used_sources = len({v[0] for v in mapping.values()})
        summary['banks'][bank] = {
            'display': spec['display'], 'velocity': spec['velocity'],
            'source_dir': spec['source_dir'], 'octave_offset': spec['octave_offset'],
            'sources_available': len(names), 'sources_used': used_sources,
            'peak_before_gain': round(peak, 4), 'gain': round(gain, 4),
            'total_bytes': total, 'files': rows,
        }
        shifts = sorted({v[1] for v in mapping.values()})
        over = [f'{midi_to_file(m)}<-{present[s]}' for m, (s, sh) in mapping.items()
                if abs(sh) > spec['design_max_shift']]
        short = [r['file'] for r in rows if r['frames'] < int(round(DURATION * SR))]
        print(f'[{bank}] {spec["display"]}: {len(rows)} notes, {used_sources}/{len(names)} sources, '
              f'max raw peak={peak:.4f}, common gain={gain:.3f} ({20 * math.log10(gain):+.1f} dB)')
        for m in (TARGET_START, TARGET_END):
            s, sh = mapping[m]
            print(f'  {midi_to_file(m):8} <- {present[s]:4} (real {midi_to_name(s)}, shift {sh:+d} st, {2 ** (sh / 12):.3f}x)')
        print(f'  shifts: {shifts}; files={len(rows)}, total={total} bytes ({total / 1e6:.2f} MB)'
              + (f'; OUT-OF-RANGE: {", ".join(over)}' if over else ''))
        if len(present) < len(names):
            missing = [n for m, n in names.items() if m not in present]
            print(f'  note: {len(missing)} repo source notes are unused for A0..C8 (not needed): {", ".join(sorted(missing))}')
        if short:
            print(f'  note: {len(short)} notes shorter than {DURATION} s (short source): {", ".join(short)}')
        del cache
    with open(MAPPING_JSON, 'w', encoding='utf-8') as f:
        json.dump(summary, f, ensure_ascii=False, indent=1)
        f.write('\n')
    print(f'mapping written: {os.path.relpath(MAPPING_JSON, ROOT)}')
    return summary


# ------------------------------------------------------------------- verify --

def expected_files():
    return [midi_to_file(m) for m in range(TARGET_START, TARGET_END + 1)]


def _load_expected_frames():
    'Expected frame count per file from the last build (None when no mapping json exists).'
    if not os.path.exists(MAPPING_JSON):
        return {}
    with open(MAPPING_JSON, encoding='utf-8') as f:
        data = json.load(f)
    out = {}
    for bank, info in data.get('banks', {}).items():
        for row in info.get('files', []):
            out[(bank, row['file'])] = int(row['frames'])
    return out


def verify(banks):
    ok = True
    full = int(round(DURATION * SR))
    expected = expected_files()
    exp_frames = _load_expected_frames()
    grand_files = 0
    grand_total = 0
    grand_short = 0
    for bank in banks:
        out_dir = os.path.join(OUT_ROOT, bank)
        got = sorted(f for f in os.listdir(out_dir) if f.lower().endswith('.wav')) if os.path.isdir(out_dir) else []
        missing = [f for f in expected if f not in got]
        extra = [f for f in got if f not in expected]
        total = 0
        peaks, rmss, durs, sizes = [], [], [], []
        bad, short = [], []
        for name in expected:
            p = os.path.join(out_dir, name)
            if not os.path.exists(p):
                continue
            size = os.path.getsize(p)
            total += size
            sizes.append(size)
            try:
                with wave.open(p, 'rb') as w:
                    ch, sw, sr, n = w.getnchannels(), w.getsampwidth(), w.getframerate(), w.getnframes()
                    raw = w.readframes(n)
                x = np.frombuffer(raw, dtype='<i2').astype(np.float32) / 32768.0
                peak = float(np.abs(x).max()) if len(x) else 0.0
                rms = float(np.sqrt((x ** 2).mean())) if len(x) else 0.0
                early = float(np.sqrt((x[:int(0.5 * sr)] ** 2).mean())) if len(x) else 0.0
                dur = n / sr
                peaks.append(peak)
                rmss.append(rms)
                durs.append(dur)
                problems = []
                if ch != 1: problems.append(f'ch={ch}')
                if sw != 2: problems.append(f'bits={sw * 8}')
                if sr != SR: problems.append(f'sr={sr}')
                if n > full: problems.append(f'frames={n}>{full}')
                exp_n = exp_frames.get((bank, name))
                if exp_n is not None:
                    if n != exp_n: problems.append(f'frames={n} (expected {exp_n})')
                elif n < full - int(0.02 * SR):
                    problems.append(f'dur={dur:.3f} (short, no mapping)')
                # Non-silence: the attack must be clearly audible (RMS of the first 0.5 s), and
                # the file as a whole must not be empty.  High piano notes decay fast, so an
                # overall-RMS floor alone would wrongly flag quiet top notes.
                if peak < 0.05 or early < 0.005:
                    problems.append(f'silent(peak={peak:.3f},rms0.5={early:.4f},rms={rms:.4f})')
                if peak > PEAK + 0.0006:
                    problems.append(f'peak={peak:.4f}>{PEAK}')
                if size != 44 + 2 * n:
                    problems.append(f'size={size}!={44 + 2 * n}')
                if int(np.sum(np.abs(x) >= 0.999)):
                    problems.append('clipped')
                if abs(float(x.mean())) > 0.003:
                    problems.append(f'dc={float(x.mean()):+.4f}')
                if len(x) >= 64 and float(np.abs(x[-64:]).max()) > 0.002:
                    problems.append('fade-out tail not silent')
                if problems:
                    bad.append(f'{name}: ' + ', '.join(problems))
                elif n < full:
                    short.append((name, dur))
            except Exception as e:  # noqa: BLE001
                bad.append(f'{name}: unreadable ({e})')
        grand_files += len(got)
        grand_total += total
        grand_short += len(short)
        print(f'[{bank}] files={len(got)}/{len(expected)} total={total} bytes ({total / 1e6:.2f} MB) '
              f'peak=[{min(peaks):.3f},{max(peaks):.3f}] rms=[{min(rmss):.3f},{max(rmss):.3f}] '
              f'dur=[{min(durs):.3f},{max(durs):.3f}]s sizes=[{min(sizes)}..{max(sizes)}]')
        if missing: print('  MISSING:', ', '.join(missing))
        if extra: print('  EXTRA:', ', '.join(extra))
        if short:
            print(f'  SHORT ({len(short)}/{len(expected)}; source shorter than {DURATION} s at this transposition, as-is): '
                  + ', '.join(f'{n}={d:.2f}s' for n, d in short))
        for b in bad:
            print('  BAD:', b)
        if missing or extra or bad:
            ok = False
    print(f'verify: {grand_files} files, {grand_total} bytes ({grand_total / 1e6:.2f} MB), '
          f'{grand_files - grand_short} full {DURATION:.3f} s + {grand_short} short -> ' + ('OK' if ok else 'FAILED'))
    return ok


# --------------------------------------------------------------------- main --

def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('stage', nargs='?', default='all', choices=['all', 'download', 'build', 'verify'])
    ap.add_argument('--banks', default='kawai,steinway,knight,fm', help='comma separated subset of banks')
    ap.add_argument('--out', default=None,
                    help='output root (default assets/sounds_full88); use --out assets/sounds after switching')
    args = ap.parse_args(argv)
    banks = [b.strip() for b in args.banks.split(',') if b.strip()]
    for b in banks:
        if b not in BANKS:
            ap.error(f'unknown bank {b!r}; choose from {list(BANKS)}')
    global OUT_ROOT
    if args.out:
        OUT_ROOT = os.path.abspath(args.out)
        print(f'output root: {OUT_ROOT}')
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
