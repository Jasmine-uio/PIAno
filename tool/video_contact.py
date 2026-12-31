from PIL import Image, ImageDraw
import os
d = r'D:\workplace\piano_app\tool\video_work2'
frames = [1,6,12,18,24,30,36,42,48,54,60,66,72,78,82]
imgs=[]
for f in frames:
    p=os.path.join(d, f'frame_{f:03d}.jpg')
    if not os.path.exists(p): continue
    im=Image.open(p).convert('RGB')
    im.thumbnail((360,480))
    imgs.append((f,im))
cols=5; rows=(len(imgs)+cols-1)//cols
W=360*cols; H=480*rows
sheet=Image.new('RGB',(W,H),(20,20,20)); dr=ImageDraw.Draw(sheet)
for i,(f,im) in enumerate(imgs):
    x=(i%cols)*360; y=(i//cols)*480
    sheet.paste(im,(x,y))
    dr.text((x+8,y+8), f'frame {f}  t={f*2-2}s', fill=(255,220,100))
sheet.save(os.path.join(d,'contact_sheet.jpg'), quality=85)
print('saved', len(imgs), sheet.size)
