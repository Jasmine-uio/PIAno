import re, json, html
p = r'D:\workplace\piano_app\tool\video_work\pianoglow.html'
text = open(p, encoding='utf-8').read()
m = re.search(r'<script type="application/json" id="sheet-player-data">(.*?)</script>', text, re.S)
data = json.loads(m.group(1))
content = data['content']
print('content len', len(content), 'transposes', data.get('transposes'))
# strip markdown header lines before the sheet
lines = content.split('\n')
sheet_lines = []
for ln in lines:
    s = ln.strip()
    if not s: continue
    if s.startswith('##') or s.startswith('---') or s.startswith('Transpose'): continue
    sheet_lines.append(ln)
print('sheet lines', len(sheet_lines))
tokens = []
for ln in sheet_lines:
    for tok in re.findall(r'\[[^\]]+\]|[A-Za-z0-9]', ln):
        if tok.startswith('['):
            tokens.append(tok[1:-1])
        else:
            tokens.append(tok)
print('tokens', len(tokens), 'notes', sum(len(t) for t in tokens), 'chords', sum(1 for t in tokens if len(t)>1))
# mapping C2..C7
rows = {
 '1234567890': ['C2','D2','E2','F2','G2','A2','B2','C3','D3','E3'],
 'qwertyuiop': ['F3','G3','A3','B3','C4','D4','E4','F4','G4','A4'],
 'asdfghjkl': ['B4','C5','D5','E5','F5','G5','A5','B5','C6'],
 'zxcvbnm': ['D6','E6','F6','G6','A6','B6','C7'],
}
key_to_note = {}
for keys, notes in rows.items():
    for k,n in zip(keys, notes): key_to_note[k]=n
used = sorted(set(''.join(tokens)))
print('used keys', ''.join(used))
missing = [k for k in used if k not in key_to_note]
print('unmapped', missing)
names = sorted(set(key_to_note[k] for k in used if k in key_to_note), key=lambda s:(int(s[-1]), 'CDEFGAB'.index(s[0])))
print('used notes', names)
# print first 30 tokens mapped
for t in tokens[:30]:
    print(t, '->', [key_to_note.get(c) for c in t])
