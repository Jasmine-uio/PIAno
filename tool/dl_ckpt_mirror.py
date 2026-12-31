import urllib.request, os
urls=[
 'https://hf-mirror.com/asigalov61/bytedance_piano_transcription/resolve/main/CRNN_note_F1%3D0.9677_pedal_F1%3D0.9186.pth',
 'https://hf-mirror.com/Genius-Society/piano_trans/resolve/main/CRNN_note_F1%3D0.9677_pedal_F1%3D0.9186.pth',
 'https://hf-mirror.com/xavriley/midi-transcription-models/resolve/main/note_F1=0.9677_pedal_F1=0.9186.pth',
]
dest=os.path.expandvars(r'%USERPROFILE%\.piano_transcription_inference_data\note_F1=0.9677_pedal_F1=0.9186.pth')
for u in urls:
    try:
        print('trying', u, flush=True)
        req=urllib.request.Request(u, headers={'User-Agent':'Mozilla/5.0'})
        with urllib.request.urlopen(req, timeout=30) as r:
            total=r.headers.get('Content-Length'); print('len', total, flush=True)
            with open(dest,'wb') as f:
                n=0
                while True:
                    b=r.read(1024*1024)
                    if not b: break
                    f.write(b); n+=len(b)
            print('downloaded', n, flush=True)
        break
    except Exception as e:
        print('ERR', repr(e), flush=True)
