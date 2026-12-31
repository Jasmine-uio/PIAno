import urllib.request, re, ssl
ctx = ssl.create_default_context(); ctx.check_hostname=False; ctx.verify_mode=ssl.CERT_NONE
for u in ['https://tw.everyonepiano.com/Midi-8850.html','https://tw.everyonepiano.com/PDF-8850.html','https://tw.everyonepiano.com/Mp3-8850.html']:
    try:
        req = urllib.request.Request(u, headers={'User-Agent':'Mozilla/5.0'})
        html = urllib.request.urlopen(req, timeout=20, context=ctx).read().decode('utf-8','ignore')
        print('===', u, len(html), '===')
        for m in sorted(set(re.findall(r'(?:href|src)=["\']([^"\']+)["\']', html))):
            low=m.lower()
            if any(s in low for s in ['mid','pdf','mp3','download','file','eop','zip','.rar']):
                print(m[:300])
        for m in sorted(set(re.findall(r'https?://[^\s"\'<>]+', html))):
            low=m.lower()
            if any(s in low for s in ['mid','pdf','mp3','download','file','eop','zip']):
                print('URL', m[:300])
        # show title / hints
        for kw in ['Midi','PDF','下載','下载','EOP']:
            idx=html.find(kw)
            if idx>=0:
                print(kw, re.sub(r'\s+',' ', html[max(0,idx-120):idx+220])[:400])
    except Exception as e:
        print('ERR',u,e)
