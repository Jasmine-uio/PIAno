import re, json
text=open(r'D:\workplace\piano_app\tool\video_work\pianoglow_alt.html',encoding='utf-8').read()
m=re.search(r'<script type="application/json" id="sheet-player-data">(.*?)</script>', text, re.S)
print('matchlen', len(m.group(1)) if m else None)
data=json.loads(m.group(1)); c=data['content']
print('contentlen', len(c))
print('newlines', c.count('\n'))
print('first 500:', c[:500].replace('\n','|'))
print('last 500:', c[-500:].replace('\n','|'))
print('lines', len(c.split('\n')))
