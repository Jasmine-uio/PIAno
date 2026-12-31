from PIL import Image
im=Image.open(r'D:\workplace\piano_app\tool\video_work2\full_30.png')
# left hand strips
for name,(y0,y1) in {'lh1':(300,390),'lh2':(520,620),'lh3':(780,900),'rh1':(230,310),'rh2':(450,530),'rh3':(710,790)}.items():
    c=im.crop((40,y0,1040,y1))
    c=c.resize((c.width*2,c.height*2), Image.LANCZOS)
    c.save(rf'D:\workplace\piano_app\tool\video_work2\{name}.png')
    print(name, c.size)
