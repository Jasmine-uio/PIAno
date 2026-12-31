from PIL import Image
im=Image.open(r'D:\workplace\piano_app\tool\video_work2\full_30.png')
print(im.size)
# score area approx y 50..700; crop 3 systems
for i,(y0,y1) in enumerate([(50,260),(250,470),(450,700)]):
    c=im.crop((40,y0,1040,y1))
    c=c.resize((c.width*2,c.height*2), Image.LANCZOS)
    c.save(rf'D:\workplace\piano_app\tool\video_work2\score_sys{i+1}.png')
    print('saved', i+1, c.size)
