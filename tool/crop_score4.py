from PIL import Image
im=Image.open(r'D:\workplace\piano_app\tool\video_work2\full_30.png')
for name,(y0,y1) in {'ghibi_sys3b':(700,1060),'ghibi_sys1b':(230,460),'ghibi_sys2b':(450,720)}.items():
    c=im.crop((30,y0,1050,y1))
    c=c.resize((c.width*2,c.height*2), Image.LANCZOS)
    c.save(rf'D:\workplace\piano_app\tool\video_work2\{name}.png')
    print(name, c.size)
