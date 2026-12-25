
import os, sys
os.environ.pop("PYTHONPATH", None); os.environ["PYTHONNOUSERSITE"]="1"
_own = os.path.normcase(os.path.join(sys.prefix,"Lib","site-packages"))
sys.path[:] = [p for p in sys.path if os.path.normcase(p).startswith(_own) or not ("hermes" in p.replace("\\","/").lower() and "site-packages" in p)]
from PIL import Image, ImageDraw
HERO=r"C:\Users\chase\lootfall\assets\sprites\hero"
ids=["human","vampire","rimeglass","colossus","fungal","automaton","ember","gilded"]
S=3; cell=48
imgs=[]
for i in ids:
    p=os.path.join(HERO,i,"body.png")
    if not os.path.exists(p): 
        print("missing",i); continue
    im=Image.open(p).convert("RGBA")
    # first frame = top-left cell (front/down pose)
    fr=im.crop((0,0,cell,cell)).resize((cell*S,cell*S),Image.NEAREST)
    imgs.append((i,fr))
pad=12; lab=20
W=len(imgs)*(cell*S+pad)+pad; H=cell*S+pad*2+lab
canvas=Image.new("RGBA",(W,H),(40,38,46,255))
d=ImageDraw.Draw(canvas)
x=pad
for i,fr in imgs:
    canvas.alpha_composite(fr,(x,pad))
    d.text((x,pad+cell*S+4), i, fill=(220,220,225,255))
    x+=cell*S+pad
out=r"C:\Users\chase\lootfall\art_probe\skin_variety_strip.png"
canvas.convert("RGB").save(out)
print("wrote",out,canvas.size,"ids=",[i for i,_ in imgs])
