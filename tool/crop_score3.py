from PIL import Image
im=Image.open(r'D:\workplace\piano_app\tool\video_work2\full_30.png')
for name,(y0,y1) in {'ghibi_sys1':(120,350),'ghibi_sys3':(490,720)}.items():
    c=im.crop((30,y0,1050,y1))
    c=c.resize((c.width*2,c.height*2), Image.LANCZOS)
    c.save(rf'D:\workplace\piano_app\tool\video_work2\{name}.png')
    print(name, c.size)
