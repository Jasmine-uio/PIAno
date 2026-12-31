import urllib.request, re, ssl
ctx = ssl.create_default_context(); ctx.check_hostname=False; ctx.verify_mode=ssl.CERT_NONE
urls = {
 'everyone': 'https://tw.everyonepiano.com/Music-8850-Time-to-Love-October.html',
 'mymusic': 'https://www.mymusic5.com/zh-hans/lazypianist/373311',
 'midi4you': 'https://midi4you.com/song/30059',
}
for k,u in urls.items():
    try:
        req = urllib.request.Request(u, headers={'User-Agent':'Mozilla/5.0'})
        html = urllib.request.urlopen(req, timeout=20, context=ctx).read().decode('utf-8','ignore')
        print('===', k, len(html), '===')
        for m in sorted(set(re.findall(r'(?:href|src)=["\']([^"\']+)["\']', html))):
            low = m.lower()
            if any(s in low for s in ['mid','pdf','download','sheet','musicxml','xml','ogg','mp3','audio','score','file']):
                print(m[:240])
        for m in sorted(set(re.findall(r'https?://[^\s"\'<>]+', html))):
            low = m.lower()
            if any(s in low for s in ['mid','pdf','download','sheet','musicxml','mp3','ogg','audio','score','file']):
                print('URL', m[:240])
    except Exception as e:
        print('ERR', k, e)
