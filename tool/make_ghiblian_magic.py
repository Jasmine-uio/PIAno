import struct, os

ROOT = r'D:\workplace\piano_app'
OUT = os.path.join(ROOT, 'assets', 'songs', 'chords', '12_ghiblian_magic_c.mid')
PPQ = 480
BPM = 70.6
beat_ms = 60000.0 / BPM

# Numbered notation from the video (1=C, 4/4, score says q=80; video loops the
# 12-bar page at ~70.6 BPM: 4 loops = 163.2 s, matching the 2:43 video).
# Each entry: (bar, beat, duration_beats, midi). Bars are 1..12.
N = {}
N['C4']=60; N['C#4']=61; N['D4']=62; N['D#4']=63; N['E4']=64; N['F4']=65; N['F#4']=66; N['G4']=67; N['G#4']=68; N['A4']=69; N['A#4']=70; N['B4']=71
N['C5']=72; N['D5']=74; N['E5']=76; N['F5']=77; N['G5']=79; N['A5']=81
N['C3']=48; N['D3']=50; N['E3']=52; N['F3']=53; N['F#3']=54; N['G3']=55; N['G#3']=56; N['A3']=57; N['A#3']=58; N['B3']=59
N['F2']=41; N['G2']=43; N['A2']=45; N['Bb2']=46; N['C2']=36; N['Bb3']=58

notes = []
def add(bar, beat, dur, name, vel=84):
    notes.append({'bar': bar, 'beat': beat, 'dur': dur, 'midi': N[name], 'vel': vel})

def rh(bar, beat, dur, name):
    add(bar, beat, dur, name, 88)

def lh(bar, beat, dur, name):
    add(bar, beat, dur, name, 62)

# ---- m1 ----
rh(1, 2.0, 1.0, 'E5'); rh(1, 3.0, 1.0, 'F5')
# ---- m2 (and m4, m10, m12) ----
def bar_f():
    rh(2, 0.0, 0.5, 'G5'); rh(2, 0.5, 0.5, 'G5'); rh(2, 1.5, 0.5, 'G5'); rh(2, 2.0, 0.5, 'G5'); rh(2, 2.5, 0.5, 'F5'); rh(2, 3.0, 0.5, 'E5'); rh(2, 3.5, 0.5, 'D5')
    lh(2, 0.0, 0.5, 'F3'); lh(2, 0.5, 0.5, 'C4'); lh(2, 1.0, 1.0, 'F4')
    lh(2, 2.0, 0.5, 'E3'); lh(2, 2.5, 0.5, 'G#3'); lh(2, 3.0, 1.0, 'D4')
bar_f()
# ---- m3 (and m11) ----
def bar_c7():
    rh(3, 0.0, 0.5, 'D5'); rh(3, 0.5, 0.25, 'E5'); rh(3, 0.75, 1.25, 'C5'); rh(3, 2.0, 1.0, 'D5'); rh(3, 3.0, 0.5, 'E5'); rh(3, 3.5, 0.25, 'E5'); rh(3, 3.75, 0.25, 'F5')
    lh(3, 0.0, 0.5, 'A2'); lh(3, 0.5, 0.5, 'E3'); lh(3, 1.0, 1.0, 'C4'); lh(3, 2.0, 1.0, 'G3'); lh(3, 2.0, 1.0, 'Bb3'); lh(3, 3.0, 1.0, 'C3')
bar_c7()
# m4 = m2
def bar_f_4():
    rh(4, 0.0, 0.5, 'G5'); rh(4, 0.5, 0.5, 'G5'); rh(4, 1.5, 0.5, 'G5'); rh(4, 2.0, 0.5, 'G5'); rh(4, 2.5, 0.5, 'F5'); rh(4, 3.0, 0.5, 'E5'); rh(4, 3.5, 0.5, 'D5')
    lh(4, 0.0, 0.5, 'F3'); lh(4, 0.5, 0.5, 'C4'); lh(4, 1.0, 1.0, 'F4')
    lh(4, 2.0, 0.5, 'E3'); lh(4, 2.5, 0.5, 'G#3'); lh(4, 3.0, 1.0, 'D4')
bar_f_4()
# ---- m5 ----
rh(5, 0.0, 0.5, 'D5'); rh(5, 0.5, 0.25, 'E5'); rh(5, 0.75, 2.25, 'C5'); rh(5, 3.0, 0.5, 'C5'); rh(5, 3.5, 0.5, 'D5')
lh(5, 0.0, 0.5, 'A2'); lh(5, 0.5, 0.5, 'E3'); lh(5, 1.0, 0.5, 'A3'); lh(5, 1.5, 0.5, 'B3'); lh(5, 2.0, 2.0, 'C4')
# ---- m6 / m8 ----
def bar_d():
    rh(6, 0.0, 1.5, 'E5'); rh(6, 1.5, 0.5, 'A4'); rh(6, 2.0, 2.0, 'C5')
    lh(6, 0.0, 0.5, 'D3'); lh(6, 0.5, 0.5, 'A3'); lh(6, 1.0, 1.0, 'C4'); lh(6, 2.0, 2.0, 'F#3')
bar_d()
# ---- m7 ----
rh(7, 0.0, 1.0, 'E4'); rh(7, 1.0, 1.0, 'F4'); rh(7, 2.0, 1.0, 'D4'); rh(7, 3.0, 0.5, 'C5'); rh(7, 3.5, 0.5, 'D5')
lh(7, 0.0, 0.5, 'G2'); lh(7, 0.5, 0.5, 'D3'); lh(7, 1.0, 0.5, 'F3'); lh(7, 1.5, 0.5, 'G3'); lh(7, 2.0, 2.0, 'B3')
# m8 = m6
def bar_d_8():
    rh(8, 0.0, 1.5, 'E5'); rh(8, 1.5, 0.5, 'A4'); rh(8, 2.0, 2.0, 'C5')
    lh(8, 0.0, 0.5, 'D3'); lh(8, 0.5, 0.5, 'A3'); lh(8, 1.0, 1.0, 'C4'); lh(8, 2.0, 2.0, 'F#3')
bar_d_8()
# ---- m9 ----
rh(9, 0.0, 2.0, 'G4'); rh(9, 2.0, 1.0, 'E5'); rh(9, 3.0, 1.0, 'F5')
lh(9, 0.0, 0.5, 'G2'); lh(9, 0.5, 0.5, 'D3'); lh(9, 1.0, 0.5, 'F2'); lh(9, 1.5, 0.5, 'G3'); lh(9, 2.0, 1.0, 'Bb3'); lh(9, 2.0, 1.0, 'C3'); lh(9, 3.0, 1.0, 'G3')
# m10 = m2, m11 = m3, m12 = m4 -> add copies with adjusted bar numbers
def bar_f10():
    rh(10, 0.0, 0.5, 'G5'); rh(10, 0.5, 0.5, 'G5'); rh(10, 1.5, 0.5, 'G5'); rh(10, 2.0, 0.5, 'G5'); rh(10, 2.5, 0.5, 'F5'); rh(10, 3.0, 0.5, 'E5'); rh(10, 3.5, 0.5, 'D5')
    lh(10, 0.0, 0.5, 'F3'); lh(10, 0.5, 0.5, 'C4'); lh(10, 1.0, 1.0, 'F4'); lh(10, 2.0, 0.5, 'E3'); lh(10, 2.5, 0.5, 'G#3'); lh(10, 3.0, 1.0, 'D4')
bar_f10()
def bar_c7_11():
    rh(11, 0.0, 0.5, 'D5'); rh(11, 0.5, 0.25, 'E5'); rh(11, 0.75, 1.25, 'C5'); rh(11, 2.0, 1.0, 'D5'); rh(11, 3.0, 0.5, 'E5'); rh(11, 3.5, 0.25, 'E5'); rh(11, 3.75, 0.25, 'F5')
    lh(11, 0.0, 0.5, 'A2'); lh(11, 0.5, 0.5, 'E3'); lh(11, 1.0, 1.0, 'C4'); lh(11, 2.0, 1.0, 'G3'); lh(11, 2.0, 1.0, 'Bb3'); lh(11, 3.0, 1.0, 'C3')
bar_c7_11()
def bar_f12():
    rh(12, 0.0, 0.5, 'G5'); rh(12, 0.5, 0.5, 'G5'); rh(12, 1.5, 0.5, 'G5'); rh(12, 2.0, 0.5, 'G5'); rh(12, 2.5, 0.5, 'F5'); rh(12, 3.0, 0.5, 'E5'); rh(12, 3.5, 0.5, 'D5')
    lh(12, 0.0, 0.5, 'F3'); lh(12, 0.5, 0.5, 'C4'); lh(12, 1.0, 1.0, 'F4'); lh(12, 2.0, 0.5, 'E3'); lh(12, 2.5, 0.5, 'G#3'); lh(12, 3.0, 1.0, 'D4')
bar_f12()

# 4 repeats of the 12-bar loop (the video stays on one 12-bar page for 2:43).
loops = 4
events_ms = []
for loop in range(loops):
    for n in notes:
        start = (loop * 12 * 4 + (n['bar'] - 1) * 4 + n['beat']) * beat_ms
        dur = n['dur'] * beat_ms * 0.94
        events_ms.append({'midi': n['midi'], 'startMs': start, 'durationMs': dur, 'velocity': n['vel']})
events_ms.sort(key=lambda n: (n['startMs'], n['midi']))

def vlq(n):
    out = [n & 0x7F]; n >>= 7
    while n:
        out.append((n & 0x7F) | 0x80); n >>= 7
    return bytes(reversed(out))

def tick(ms):
    return int(round(ms / 1000.0 * BPM / 60.0 * PPQ))

ev = []
title = '12_Ghiblian Magic · C调'.encode('utf-8')
ev.append((0, 0, b'\xff\x03' + vlq(len(title)) + title))
tempo = int(round(60_000_000 / BPM))
ev.append((0, 0, b'\xff\x51\x03' + tempo.to_bytes(3, 'big')))
ev.append((0, 0, b'\xff\x58\x04\x04\x02\x18\x08'))
ev.append((0, 0, b'\xc0\x00'))
for n in events_ms:
    on = tick(n['startMs']); off = tick(n['startMs'] + n['durationMs'])
    if off <= on: off = on + 1
    ev.append((on, 2, bytes([0x90, n['midi'], n['velocity']])))
    ev.append((off, 1, bytes([0x80, n['midi'], 0])))
ev.sort(key=lambda e: (e[0], e[1]))
track = b''; last = 0
for t, _, d in ev:
    track += vlq(t - last) + d; last = t
track += b'\x00\xff\x2f\x00'
with open(OUT, 'wb') as f:
    f.write(b'MThd' + struct.pack('>IHHH', 6, 0, 1, PPQ))
    f.write(b'MTrk' + struct.pack('>I', len(track)) + track)
print('wrote', OUT, os.path.getsize(OUT), 'notes', len(events_ms), 'bpm', BPM, 'dur', loops * 12 * 4 * beat_ms / 1000.0)
