from PIL import Image,ImageDraw,ImageFont
from pathlib import Path
p=Path(__file__).parent
font_path="/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
bold_path="/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
def font(size,bold=False): return ImageFont.truetype(bold_path if bold else font_path,size)
w,h=1470,1530
im=Image.new("RGB",(w,h),"#24302e");d=ImageDraw.Draw(im)
d.text((42,24),"DREI REICHE  ·  M8",font=font(42,True),fill="#f3ead4")
d.text((43,76),"Berufsfiguren aus dem tatsächlichen Godot-Modell",font=font(24),fill="#bfc9bf")
for col,label in enumerate(["ALPEN","HOCHLAND","FLUSSREICH"]):
    x=40+col*470;d.text((x+220,127),label,font=font(23,True),fill="#e3c18d",anchor="mm")
for row,role in enumerate(["Holzfäller","Steinmetz","Förster"]):
    for col in range(3):
        x=40+col*470;y=164+row*446
        img=Image.open(p/f"m8_worker_{row*3+col}.png").convert("RGB")
        im.paste(img.crop((0,13,430,409)),(x,y))
        d.rectangle((x,y+396,x+430,y+436),fill="#35453f")
        d.text((x+215,y+415),role,font=font(21,True),fill="#e8e2d4",anchor="mm")
d.text((43,h-32),"Modellrender · exportierte Meshes und Werkzeugposen · keine Gameplay-Aufnahme",font=font(19),fill="#bfc9bf")
im.save(p/"M8-Berufsfiguren-Modellrender.png")
