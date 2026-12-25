
import os, sys
os.environ.pop("PYTHONPATH", None); os.environ["PYTHONNOUSERSITE"]="1"
_own = os.path.normcase(os.path.join(sys.prefix,"Lib","site-packages"))
sys.path[:] = [p for p in sys.path if os.path.normcase(p).startswith(_own) or not ("hermes" in p.replace("\\","/").lower() and "site-packages" in p)]
from PIL import Image
R=r"C:\Users\chase\lootfall\assets\sprites\hero"
F=r"C:\Users\chase\lootfall\assets\sprites\hero_f"
m=Image.open(os.path.join(R,"human","body.png")).convert("RGBA")
f=Image.open(os.path.join(F,"human_f.png")).convert("RGBA")
print("male",m.size,"female",f.size)
S=3
pad=16
W=max(m.width,f.width)*S+pad*3; H=max(m.height,f.height)*S+pad*2
canvas=Image.new("RGBA",(W,H),(40,38,46,255))
canvas.alpha_composite(m.resize((m.width*S,m.height*S),Image.NEAREST),(pad,pad))
canvas.alpha_composite(f.resize((f.width*S,f.height*S),Image.NEAREST),(pad*2+m.width*S,pad))
out=r"C:\Users\chase\lootfall\art_probe\female_pilot_compare.png"
canvas.convert("RGB").save(out)
print("wrote",out,canvas.size)
