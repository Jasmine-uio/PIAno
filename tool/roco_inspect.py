import urllib.request, re, ssl
u='https://rocomusic.cn/scores/f084b496-a0ce-41bf-8ec8-227ae4ebee44'
req=urllib.request.Request(u, headers={'User-Agent':'Mozilla/5.0'})
html=urllib.request.urlopen(req, timeout=20).read().decode('utf-8','ignore')
print('len', len(html))
for pat in [r'https?://[^\s"\'<>]+\.(?:mid|midi|mp3|wav|xml|musicxml)[^\s"\'<>]*', r'[^\s"\'<>]*\.mid[^\s"\'<>]*', r'/api/[^\s"\'<>]+', r'f084b496[^\s"\'<>]*', r'download[^\s"\'<>]*']:
    for m in sorted(set(re.findall(pat, html)))[:20]:
        print(pat[:30], '=>', m[:200])
