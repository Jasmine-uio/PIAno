import json, os, struct, math

ROOT = r'D:\workplace\piano_app'
SRC = os.path.join(ROOT, 'tool', 'arrangement_sources')
OUT = os.path.join(ROOT, 'assets', 'songs', 'chords')
os.makedirs(OUT, exist_ok=True)
PPQ = 480


def vlq(n):
    out = [n & 0x7F]
    n >>= 7
    while n:
        out.append((n & 0x7F) | 0x80)
        n >>= 7
    return bytes(reversed(out))


def write_midi(path, bpm, title, notes, time_sig=(4, 4)):
    events = []

    def tick(ms):
        return int(round(ms / 1000.0 * bpm / 60.0 * PPQ))

    name = title.encode('utf-8')
    events.append((0, 0, b'\xff\x03' + vlq(len(name)) + name))
    tempo = int(round(60_000_000 / bpm))
    events.append((0, 0, b'\xff\x51\x03' + tempo.to_bytes(3, 'big')))
    num, den = time_sig
    events.append((0, 0, b'\xff\x58\x04' + bytes([num, int(math.log2(den)), 24, 8])))
    events.append((0, 0, b'\xc0\x00'))
    for n in notes:
        vel = max(1, min(127, int(n.get('velocity', 80))))
        on = tick(n['startMs'])
        off = tick(n['startMs'] + n['durationMs'])
        if off <= on:
            off = on + 1
        events.append((on, 2, bytes([0x90, int(n['midi']), vel])))
        events.append((off, 1, bytes([0x80, int(n['midi']), 0])))
    events.sort(key=lambda e: (e[0], e[1]))
    track = b''
    last = 0
    for t, _, data in events:
        track += vlq(t - last) + data
        last = t
    track += b'\x00\xff\x2f\x00'
    with open(path, 'wb') as f:
        f.write(b'MThd' + struct.pack('>IHHH', 6, 0, 1, PPQ))
        f.write(b'MTrk' + struct.pack('>I', len(track)) + track)
    print(f'wrote {path}: {len(notes)} notes, bpm={bpm}')


def load(name):
    with open(os.path.join(SRC, name + '.json'), encoding='utf-8') as f:
        return json.load(f)


# Voicings are [root, third, fifth, octave], all within C3..C5 so the new
# versions are playable in practice mode 2 (C3-C6) while staying C major.
VOICINGS = {
    'C': [48, 52, 55, 60],
    'G': [55, 59, 62, 67],
    'Am': [57, 60, 64, 69],
    'Em': [52, 55, 59, 64],
    'F': [53, 57, 60, 65],
    'Dm': [50, 53, 57, 62],
}
# root - fifth - octave - fifth - third - fifth - octave - fifth (eighth notes)
PATTERN = [0, 2, 3, 2, 1, 2, 3, 2]


def add_arpeggio(notes, bars, bar_ms, velocity=62, gap_ms=12.0):
    step = bar_ms / 8.0
    for bi, chord in enumerate(bars):
        v = VOICINGS[chord]
        for k, idx in enumerate(PATTERN):
            notes.append({
                'midi': v[idx],
                'startMs': bi * bar_ms + k * step,
                'durationMs': max(40.0, step - gap_ms),
                'velocity': velocity,
            })


# ---------------- Canon (C major, 80 BPM, 8 bars) ----------------
kanon = load('kanon')
notes = []
for n in kanon['notes']:
    notes.append({'midi': n['midi'], 'startMs': n['startMs'], 'durationMs': n['durationMs'], 'velocity': 88})
# C G Am Em F C Dm C, matching the 8-bar / 24s melody.
add_arpeggio(notes, ['C', 'G', 'Am', 'Em', 'F', 'C', 'Dm', 'C'], 3000.0, velocity=60)
write_midi(os.path.join(OUT, '06_kanon_c_chords.mid'), 80, '06_卡农 · C调和弦版', notes)

# ---------------- Lies (transposed G -> C, +5 semitones) ----------------
# Source 09 is G major (G-D-Em-C). +5 gives C major (C-G-Am-F), all white keys.
lies = load('lies')
notes = []
melody_count = 0
for n in lies['notes']:
    if n['midi'] >= 60:
        notes.append({'midi': n['midi'] + 5, 'startMs': n['startMs'], 'durationMs': n['durationMs'], 'velocity': 92})
        melody_count += 1
# 16 bars: C G Am F x3, then C G Am C (source's last bar is G -> C).
bars = ['C', 'G', 'Am', 'F'] * 3 + ['C', 'G', 'Am', 'C']
add_arpeggio(notes, bars, 1920.0, velocity=64)
write_midi(os.path.join(OUT, '09_lies_c_chords.mid'), 125, '09_Lies · C调和弦版', notes)
print('lies melody notes:', melody_count)

# ---------------- Departures (transposed D -> C, -2 semitones) ----------------
dep = load('departures')
notes = []
melody_count = 0
for n in dep['notes']:
    if n['midi'] >= 64:
        notes.append({'midi': n['midi'] - 2, 'startMs': n['startMs'], 'durationMs': n['durationMs'], 'velocity': 92})
        melody_count += 1
# Source final chord is D3-A3-D4-D5; -2 => C3-G3-C4-C5. Add the inner C4.
notes.append({'midi': 60, 'startMs': 50000, 'durationMs': 3333, 'velocity': 84})
bars = ['C', 'G', 'Am', 'F'] * 3 + ['C', 'G', 'Am', 'C']
add_arpeggio(notes, bars, 53333.0 / 16.0, velocity=64, gap_ms=14.0)
write_midi(os.path.join(OUT, '10_departures_c_chords.mid'), 72, '10_Departures · C调和弦版', notes)
print('departures melody notes:', melody_count)
