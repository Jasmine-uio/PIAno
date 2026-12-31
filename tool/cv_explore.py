import cv2, numpy as np, os
video = r'D:\xwechat_files\wxid_se2gveeas20722_4472\msg\video\2026-12\ad08d3b13aa88463074b275a32d7c9dd.mp4'
cap = cv2.VideoCapture(video)
print('opened', cap.isOpened(), 'fps', cap.get(cv2.CAP_PROP_FPS), 'frames', cap.get(cv2.CAP_PROP_FRAME_COUNT))
out = r'D:\workplace\piano_app\tool\video_work\cvdebug'
os.makedirs(out, exist_ok=True)
for t in [10, 20, 60, 90]:
    cap.set(cv2.CAP_PROP_POS_MSEC, t*1000)
    ok, frame = cap.read()
    if not ok:
        print('fail', t); continue
    gray = cv2.cvtColor(frame, cv2.COLOR_BGR2GRAY)
    # only above keyboard
    region = gray[:312, :].copy()
    # bright mask
    _, mask = cv2.threshold(region, 180, 255, cv2.THRESH_BINARY)
    contours, _ = cv2.findContours(mask, cv2.RETR_LIST, cv2.CHAIN_APPROX_SIMPLE)
    cands=[]
    for c in contours:
        x,y,w,h = cv2.boundingRect(c)
        if w < 3 or w > 25 or h < 10 or h > 320: continue
        # vertical bar aspect
        if h < w*1.5: continue
        area = cv2.contourArea(c)
        rect = w*h
        if rect <= 0: continue
        rectness = area/rect
        # outer outline contour area should be high; interior hole contours low
        if rectness < 0.3: continue
        cands.append((x,y,w,h,round(rectness,2)))
    cands = sorted(set(cands), key=lambda q:(q[0], q[1]))
    print('t', t, 'candidates', len(cands))
    print(cands[:40])
    vis = frame.copy()
    for x,y,w,h,r in cands:
        cv2.rectangle(vis, (x,y), (x+w,y+h), (0,255,0), 1)
    cv2.imwrite(os.path.join(out, f'debug_{t}.png'), vis)
    cv2.imwrite(os.path.join(out, f'mask_{t}.png'), mask)
