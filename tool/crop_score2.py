from PIL import Image
im=Image.open(r'D:\workplace\piano_app\tool\video_work2\full_30.png')
for i,(y0,y1) in enumerate([(150,340),(330,520),(500,720),(650,860)]):
    c=im.crop((40,y0,1040,y1))
    c=c.resize((c.width*2,c.height*2), Image.LANCZOS)
    c.save(rf'D:\workplace\piano_app\tool\video_work2\score2_sys{i+1}.png')
    print(i+1, c.size)
