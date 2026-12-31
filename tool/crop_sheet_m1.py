from PIL import Image
im=Image.open(r'C:\Users\31499\.dsh\attachments\v1\objects\3f\3fc9edfd29a9e28c7960fba0e1d8e03e50ddafa7d8d6ffe8bc9bbdb1fdf0f9a0')
print(im.size)
c=im.crop((60,330,1000,560)); c=c.resize((c.width*2,c.height*2), Image.LANCZOS); c.save(r'D:\workplace\piano_app\tool\video_work2\sheet_p1_m1.png'); print(c.size)
