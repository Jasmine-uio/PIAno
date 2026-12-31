import cv2, numpy as np
video = r'D:\xwechat_files\wxid_se2gveeas20722_4472\msg\video\2026-12\ad08d3b13aa88463074b275a32d7c9dd.mp4'
cap = cv2.VideoCapture(video)
cap.set(cv2.CAP_PROP_POS_MSEC, 60*1000)
ok, frame = cap.read()
gray = cv2.cvtColor(frame, cv2.COLOR_BGR2GRAY)
print('shape', gray.shape)
# row mean profile 280..430
for y in range(300, 341, 2):
    print(y, round(float(gray[y].mean()),1), round(float(gray[y,:100].mean()),1))
# runs at selected rows
def runs(row, thr):
    b = row > thr
    out=[]; s=None
    for i,v in enumerate(b):
        if v and s is None: s=i
        if not v and s is not None:
            out.append((s,i-1,i-s)); s=None
    if s is not None: out.append((s,len(b)-1,len(b)-s))
    return out
for y in [314, 316, 320, 325, 330]:
    rr = runs(gray[y], 110)
    print('y', y, 'bright runs', len(rr), rr[:20])
    dd = runs(~(gray[y] > 110), 0)
    print('  dark runs', len(dd), dd[:20])
