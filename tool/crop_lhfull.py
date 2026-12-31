from PIL import Image
im=Image.open(r'D:\workplace\piano_app\tool\video_work2\full_30.png')
for name,(x0,y0,x1,y1) in {'m3_lh_full':(500,350,860,460),'m5_lh_full':(40,610,1050,730),'m9_lh_full':(40,880,1050,1010)}.items():
    c=im.crop((x0,y0,x1,y1)); c=c.resize((c.width*3,c.height*3), Image.LANCZOS); c.save(rf'D:\workplace\piano_app\tool\video_work2\{name}.png'); print(name, c.size)
