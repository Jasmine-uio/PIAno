import cv2, numpy as np
video = r'D:\xwechat_files\wxid_se2gveeas20722_4472\msg\video\2026-12\ad08d3b13aa88463074b275a32d7c9dd.mp4'
cap = cv2.VideoCapture(video)
cap.set(cv2.CAP_PROP_POS_MSEC, 60*1000)
ok, frame = cap.read()
gray = cv2.cvtColor(frame, cv2.COLOR_BGR2GRAY)
for y in [370, 380, 390, 400, 410]:
    row = gray[y]
    # find local minima (gaps between white keys) on left 0..260 and right 720..960
    mins=[]
    for x in range(2, 958):
        if row[x] < 100 and row[x] <= row[x-1] and row[x] < row[x+1]:
            mins.append(x)
    print('y', y, 'dark minima count', len(mins), 'first', mins[:25], 'last', mins[-25:])
    print(' left diffs', np.diff(mins[:20]).tolist() if len(mins)>2 else [])
    print(' right diffs', np.diff(mins[-20:]).tolist() if len(mins)>2 else [])
# keyboard top: find y where row mean transitions; already ~314
# test bar x centers vs white key boundaries: print bright runs at y=360 in left edge
for y in [350, 360, 380]:
    row = gray[y]
    b = row > 120
    runs=[]; s=None
    for i,v in enumerate(b):
        if v and s is None: s=i
        if not v and s is not None:
            if i-s > 5: runs.append((s,i-1,i-s))
            s=None
    print('y', y, 'bright runs first/last', runs[:12], runs[-12:])
