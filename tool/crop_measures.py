from PIL import Image
im=Image.open(r'D:\workplace\piano_app\tool\video_work2\full_30.png')
crops={
 'm2_rh':(330,250,580,360),'m2_lh':(330,350,580,450),
 'm3_rh':(550,250,830,360),'m3_lh':(550,350,830,450),
 'm4_rh':(800,250,1050,360),'m4_lh':(800,350,1050,450),
}
for name,(x0,y0,x1,y1) in crops.items():
    c=im.crop((x0,y0,x1,y1))
    c=c.resize((c.width*4,c.height*4), Image.LANCZOS)
    c.save(rf'D:\workplace\piano_app\tool\video_work2\{name}.png')
    print(name, c.size)
