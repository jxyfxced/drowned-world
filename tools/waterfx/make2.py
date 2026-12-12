from PIL import Image, ImageDraw, ImageFilter
import math, random
random.seed(7)
S=4
def ring():
    W=128*S; im=Image.new('RGBA',(W,W),(0,0,0,0)); d=ImageDraw.Draw(im)
    c=W/2
    pts_o=[];pts_i=[]
    for i in range(0,361,4):
        a=math.radians(i); wob=1+0.04*math.sin(a*5)+0.03*math.sin(a*9+1)
        pts_o.append((c+c*0.92*wob*math.cos(a), c+c*0.92*wob*math.sin(a)))
        pts_i.append((c+c*0.8*wob*math.cos(a), c+c*0.8*wob*math.sin(a)))
    d.polygon(pts_o,fill=(255,255,255,255)); d.polygon(pts_i,fill=(220,245,255,0))
    # bubbles along the ring
    for k in range(26):
        a=random.random()*6.283; r=c*(0.7+random.random()*0.25); br=c*(0.02+random.random()*0.035)
        x,y=c+r*math.cos(a),c+r*math.sin(a)
        d.ellipse([x-br,y-br,x+br,y+br],fill=(255,255,255,255))
    return im.resize((128,128),Image.LANCZOS)
def foam():
    W=128*S; im=Image.new('RGBA',(W,W),(0,0,0,0)); d=ImageDraw.Draw(im)
    c=W/2
    for k in range(60):
        a=random.random()*6.283; r=c*0.75*math.sqrt(random.random()); br=c*(0.05+random.random()*0.12)*(1-r/c*0.6)
        x,y=c+r*math.cos(a),c+r*math.sin(a)
        d.ellipse([x-br,y-br,x+br,y+br],fill=(255,255,255,235))
    for k in range(30):
        a=random.random()*6.283; r=c*0.7*math.sqrt(random.random()); br=c*0.025
        x,y=c+r*math.cos(a),c+r*math.sin(a)
        d.ellipse([x-br,y-br,x+br,y+br],fill=(200,235,255,0))
    return im.resize((128,128),Image.LANCZOS)
ring().save('ring.png'); foam().save('foam.png')
bg=Image.new('RGBA',(300,150),(20,90,150,255))
bg.alpha_composite(ring(),(10,10)); bg.alpha_composite(foam(),(160,10)); bg.save('preview2.png')
