import concurrent.futures, os, urllib.parse, urllib.request, sys
base = 'https://raw.githubusercontent.com/sgossner/VCSL/master/' + urllib.parse.quote('Chordophones/Zithers/Grand Piano, Kawai/Sustains/')
out = r'D:\workplace\piano_app\tool\sources\kawai'
notes = ['C3','D3','E3','F#3','G#3','A#3','C4','D4','E4','F#4','G#4','A#4','C5','D#5','F#5','A5','C6']
vels = [1, 3]
def dl(job):
    note, vel = job
    name = f'GPiano_sus_{note}_v{vel}_rr1_Player.wav'
    path = os.path.join(out, name)
    if os.path.exists(path) and os.path.getsize(path) > 50000:
        return (name, os.path.getsize(path), 'cached')
    url = base + urllib.parse.quote(name)
    err = ''
    for attempt in range(4):
        try:
            req = urllib.request.Request(url, headers={'User-Agent':'dsh'})
            with urllib.request.urlopen(req, timeout=60) as r:
                data = r.read()
            if len(data) < 50000: raise RuntimeError(f'too small {len(data)}')
            with open(path, 'wb') as f: f.write(data)
            return (name, len(data), 'ok')
        except Exception as e:
            err = str(e)
    return (name, 0, 'FAIL ' + err)
jobs = [(n,v) for n in notes for v in vels]
with concurrent.futures.ThreadPoolExecutor(max_workers=6) as ex:
    results = list(ex.map(dl, jobs))
for name, size, status in results:
    print(f'{status:8} {size/1024:8.1f} KB  {name}')
print('TOTAL', round(sum(s for _,s,_ in results)/1024/1024, 1), 'MB;', sum(1 for _,_,st in results if st.startswith('FAIL')), 'failures')
