from PIL import Image
im=Image.open(r'D:\workplace\piano_app\tool\video_work2\full_30.png')
for name,(y0,y1) in {'zlh1':(350,470),'zlh2':(610,730),'zlh3':(880,1010),'zrh1':(250,360),'zrh2':(500,620),'zrh3':(760,890)}.items():
    c=im.crop((40,y0,1050,y1))
    c=c.resize((c.width*2,c.height*2), Image.LANCZOS)
    c.save(rf'D:\workplace\piano_app\tool\video_work2\{name}.png')
    print(name, c.size)
