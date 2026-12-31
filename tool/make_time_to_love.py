import re, json, struct, math, os

ROOT = r'D:\workplace\piano_app'
html_path = os.path.join(ROOT, 'tool', 'video_work', 'pianoglow_alt.html')
out_path = os.path.join(ROOT, 'assets', 'songs', 'chords', '11_time_to_love_c_full.mid')
PPQ = 480

text = open(html_path, encoding='utf-8').read()
m = re.search(r'<script type="application/json" id="sheet-player-data">(.*?)</script>', text, re.S)
data = json.loads(m.group(1))
content = data['content']
lines = content.split('\n')
sheet_lines = []
for ln in lines:
    s = ln.strip()
    if not s: continue
    if 'http' in s and s.startswith('['): continue
    if s.startswith('\\') or s.startswith('Transpose') or s.startswith('-6'): continue
    if s.startswith('##') or s.startswith('---'): continue
    sheet_lines.append(ln)
raw = []
for ln in sheet_lines:
    for tok in re.findall(r'\[[^\]]+\]|[A-Za-z0-9]|-', ln):
        raw.append(tok)
rows = {
    '1234567890': ['C2', 'D2', 'E2', 'F2', 'G2', 'A2', 'B2', 'C3', 'D3', 'E3'],
    'qwertyuiop': ['F3', 'G3', 'A3', 'B3', 'C4', 'D4', 'E4', 'F4', 'G4', 'A4'],
    'asdfghjkl': ['B4', 'C5', 'D5', 'E5', 'F5', 'G5', 'A5', 'B5', 'C6'],
    'zxcvbnm': ['D6', 'E6', 'F6', 'G6', 'A6', 'B6', 'C7'],
}
key_to_note = {}
for keys, names in rows.items():
    for k, n in zip(keys, names): key_to_note[k] = n
note_to_midi = {}
for octave in range(0, 9):
    for i, name in enumerate(['C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#', 'A', 'A#', 'B']):
        note_to_midi[f'{name}{octave}'] = 12 * (octave + 1) + i

video_ms = 169530.0
step_ms = video_ms / len(raw)
# 32nd-note steps: 44 bars at ~62.3 BPM.
bpm = 60.0 / (step_ms / 1000.0 * 8.0)
print('raw tokens', len(raw), 'step_ms', round(step_ms, 3), 'bpm', round(bpm, 3))

groups = []  # (start_step, [midi], duration_steps)
cur = None
for tok in raw:
    if tok == '-':
        if cur is not None: cur[2] += 1
        continue
    content_tok = tok[1:-1] if tok.startswith('[') else tok
    midis = [note_to_midi[key_to_note[c]] for c in content_tok]
    cur = [len(groups) if False else 0, midis, 1]
    # place at current step index (number of steps consumed so far)
    start_step = 0
    # compute start from sum of lengths of previous tokens: easier track below
    groups.append(cur)
    # store start step separately
    cur.append(0)
# recompute starts properly
step_pos = 0
groups = []
cur = None
for tok in raw:
    if tok == '-':
        if cur is not None:
            cur['dur'] += 1
        step_pos += 1
        continue
    content_tok = tok[1:-1] if tok.startswith('[') else tok
    midis = [note_to_midi[key_to_note[c]] for c in content_tok]
    cur = {'start': step_pos, 'midis': midis, 'dur': 1}
    groups.append(cur)
    step_pos += 1

print('groups', len(groups), 'notes', sum(len(g['midis']) for g in groups), 'steps', step_pos)
allmidi = [m for g in groups for m in g['midis']]
print('range', min(allmidi), max(allmidi), 'black', [m for m in allmidi if m % 12 in (1,3,6,8,10)][:5])
notes = []
for g in groups:
    start = g['start'] * step_ms
    dur = g['dur'] * step_ms * 0.96
    for midi in g['midis']:
        notes.append({'midi': midi, 'startMs': start, 'durationMs': dur, 'velocity': 86})

def vlq(n):
    out = [n & 0x7F]; n >>= 7
    while n:
        out.append((n & 0x7F) | 0x80); n >>= 7
    return bytes(reversed(out))

def tick(ms):
    return int(round(ms / 1000.0 * bpm / 60.0 * PPQ))

events = []
title = '11_Time to Love · C调完整版'.encode('utf-8')
events.append((0, 0, b'\xff\x03' + vlq(len(title)) + title))
tempo = int(round(60_000_000 / bpm))
events.append((0, 0, b'\xff\x51\x03' + tempo.to_bytes(3, 'big')))
events.append((0, 0, b'\xff\x58\x04\x04\x02\x18\x08'))
events.append((0, 0, b'\xc0\x00'))
for n in notes:
    on = tick(n['startMs']); off = tick(n['startMs'] + n['durationMs'])
    if off <= on: off = on + 1
    events.append((on, 2, bytes([0x90, n['midi'], n['velocity']])))
    events.append((off, 1, bytes([0x80, n['midi'], 0])))
events.sort(key=lambda e: (e[0], e[1]))
track = b''; last = 0
for t, _, data_ in events:
    track += vlq(t - last) + data_; last = t
track += b'\x00\xff\x2f\x00'
with open(out_path, 'wb') as f:
    f.write(b'MThd' + struct.pack('>IHHH', 6, 0, 1, PPQ))
    f.write(b'MTrk' + struct.pack('>I', len(track)) + track)
print('wrote', out_path, os.path.getsize(out_path))
