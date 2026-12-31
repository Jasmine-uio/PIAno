import re, json
p = r'D:\workplace\piano_app\tool\video_work\pianoglow_alt.html'
text = open(p, encoding='utf-8').read()
m = re.search(r'<script type="application/json" id="sheet-player-data">(.*?)</script>', text, re.S)
data = json.loads(m.group(1))
content = data['content']
print('transposes', data.get('transposes'))
lines = content.split('\n')
sheet_lines=[]
for ln in lines:
    s=ln.strip()
    if not s or s.startswith('##') or s.startswith('---') or s.startswith('Transpose') or s.startswith('[') or s.startswith('\\'):
        # '[' line is the trello link; skip only if it is a single link line
        if s.startswith('[') and s.endswith(')') and 'http' in s:
            continue
        if s.startswith('\\') or s.startswith('Transpose'):
            continue
    sheet_lines.append(ln)
# simpler: skip known header lines
sheet_lines=[ln for ln in lines if ln.strip() and not (('http' in ln and ln.strip().startswith('[')) or ln.strip().startswith('\\') or ln.strip().startswith('Transpose') or ln.strip().startswith('-6'))]
print('lines', len(sheet_lines), 'first', sheet_lines[0][:80] if sheet_lines else '')
# tokenize: groups [..] or single chars, plus dashes as hold tokens (outside brackets)
raw_tokens=[]
for ln in sheet_lines:
    for tok in re.findall(r'\[[^\]]+\]|[A-Za-z0-9]|-', ln):
        raw_tokens.append(tok)
print('raw tokens', len(raw_tokens))
groups=[]; holds=0
for tok in raw_tokens:
    if tok == '-':
        holds += 1
    else:
        groups.append(tok)
print('groups', len(groups), 'holds', holds, 'notes', sum(len(g[1:-1]) if g.startswith('[') else 1 for g in groups))
# mapping
rows = {
 '1234567890': ['C2','D2','E2','F2','G2','A2','B2','C3','D3','E3'],
 'qwertyuiop': ['F3','G3','A3','B3','C4','D4','E4','F4','G4','A4'],
 'asdfghjkl': ['B4','C5','D5','E5','F5','G5','A5','B5','C6'],
 'zxcvbnm': ['D6','E6','F6','G6','A6','B6','C7'],
}
key_to_note={}
for keys,names in rows.items():
    for k,n in zip(keys,names): key_to_note[k]=n
used=set(''.join(g[1:-1] if g.startswith('[') else g for g in groups))
print('used keys', ''.join(sorted(used)))
print('unmapped', [k for k in used if k not in key_to_note])
names=sorted(set(key_to_note[k] for k in used if k in key_to_note), key=lambda s:(int(s[-1]),'CDEFGAB'.index(s[0])))
print('range notes', names[0], names[-1], 'count', len(names))
# total steps: each group one step; each '-' extends previous group by one step (assume)
# Count steps by summing 1 + following dashes
steps=0
for tok in raw_tokens:
    if tok == '-':
        steps += 1
    else:
        steps += 1
print('steps incl holds', steps)
print('first 40 raw', raw_tokens[:40])
