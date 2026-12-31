import cv2, numpy as np, os
video = r'D:\xwechat_files\wxid_se2gveeas20722_4472\msg\video\2026-12\ad08d3b13aa88463074b275a32d7c9dd.mp4'
cap = cv2.VideoCapture(video)
out = r'D:\workplace\piano_app\tool\video_work\cvdebug'
os.makedirs(out, exist_ok=True)

def detect(frame, thr=160):
    gray = cv2.cvtColor(frame, cv2.COLOR_BGR2GRAY)
    region = gray[:312, :]
    _, mask = cv2.threshold(region, thr, 255, cv2.THRESH_BINARY)
    # close tiny gaps in outlines
    # mask = cv2.morphologyEx(mask, cv2.MORPH_CLOSE, np.ones((2,2),np.uint8))
    contours, _ = cv2.findContours(mask, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_SIMPLE)
    cands=[]
    for c in contours:
        x,y,w,h = cv2.boundingRect(c)
        if w < 5 or w > 20 or h < 12 or h > 320: continue
        if h < w*1.4: continue
        area = cv2.contourArea(c)
        rect = w*h
        if rect <= 0: continue
        rectness = area/rect
        if rectness < 0.55: continue
        cands.append((x,y,w,h,round(rectness,2)))
    # merge near-duplicates (same x range & overlapping y)
    cands.sort(key=lambda q:(q[0], q[1]))
    merged=[]
    for c in cands:
        x,y,w,h,r=c
        placed=False
        for m in merged:
            if abs((x+w/2)-(m[0]+m[2]/2)) < 4 and not (y+h < m[1]-2 or y > m[1]+m[3]+2):
                # keep larger area
                if w*h > m[2]*m[3]:
                    m[:] = [x,y,w,h,r]
                placed=True; break
        if not placed: merged.append([x,y,w,h,r])
    return merged

for t in [20, 60, 90]:
    cap.set(cv2.CAP_PROP_POS_MSEC, t*1000)
    ok, frame = cap.read()
    for thr in [140, 160, 180]:
        cands = detect(frame, thr)
        print('t', t, 'thr', thr, 'n', len(cands), cands)
    cands = detect(frame, 140)
    vis = frame.copy()
    for x,y,w,h,r in cands:
        cv2.rectangle(vis, (x,y), (x+w,y+h), (0,255,0), 1)
        cv2.putText(vis, str(x), (x, max(10,y-2)), cv2.FONT_HERSHEY_SIMPLEX, 0.3, (0,255,0), 1)
    cv2.imwrite(os.path.join(out, f'debug2_{t}.png'), vis)
