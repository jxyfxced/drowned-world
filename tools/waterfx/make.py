from PIL import Image, ImageDraw, ImageFilter, ImageChops
import math
S=4
def droplet():
    W,H=64*S,64*S
    im=Image.new('RGBA',(W,H),(0,0,0,0))
    d=ImageDraw.Draw(im)
    # teardrop: circle at bottom + point at top
    cx,cy,r=W/2,H*0.64,W*0.27
    pts=[]
    for i in range(0,361,3):
        a=math.radians(i)
        pts.append((cx+r*math.cos(a), cy+r*math.sin(a)))
    tip=(cx,H*0.08)
    # tangent points
    shape=Image.new('L',(W,H),0); sd=ImageDraw.Draw(shape)
    sd.ellipse([cx-r,cy-r,cx+r,cy+r],fill=255)
    sd.polygon([tip,(cx-r*0.93,cy-r*0.35),(cx+r*0.93,cy-r*0.35)],fill=255)
    rim=Image.new('RGBA',(W,H),(40,150,220,255))
    im.paste(rim,(0,0),shape)
    inner=shape.filter(ImageFilter.MinFilter(4*S+1))
    fill=Image.new('RGBA',(W,H),(0,0,0,0))
    g=Image.linear_gradient('L').resize((W,H))
    top=Image.new('RGBA',(W,H),(235,252,255,255)); bot=Image.new('RGBA',(W,H),(120,215,250,255))
    grad=Image.composite(bot,top,g)
    im.paste(grad,(0,0),inner)
    d=ImageDraw.Draw(im)
    d.ellipse([cx-r*0.55,cy-r*0.55,cx-r*0.05,cy-r*0.05],fill=(255,255,255,255))
    return im.resize((64,64),Image.LANCZOS)
def lens(w,h,trail=False):
    W,H=w*S,h*S
    im=Image.new('RGBA',(W,H),(0,0,0,0))
    r=W*0.42; cx=W/2; cy=H-r-W*0.06
    if trail:
        tr=Image.new('L',(W,H),0); td=ImageDraw.Draw(tr)
        for y in range(int(cy)):
            f=y/cy
            wid=r*0.45*f
            td.line([(cx-wid,y),(cx+wid,y)],fill=int(70*f))
        im.paste(Image.new('RGBA',(W,H),(200,235,255,255)),(0,0),tr)
    body=Image.new('L',(W,H),0); bd=ImageDraw.Draw(body)
    bd.ellipse([cx-r,cy-r,cx+r,cy+r],fill=70)
    im.paste(Image.new('RGBA',(W,H),(170,225,255,255)),(0,0),body)
    # dark refractive rim, heavier at the bottom
    rim=Image.new('L',(W,H),0); rd=ImageDraw.Draw(rim)
    rd.ellipse([cx-r,cy-r,cx+r,cy+r],outline=170,width=int(r*0.16))
    mask=Image.linear_gradient('L').resize((W,H)).point(lambda v: 80+v*0.68)
    rim=ImageChops.multiply(rim,mask).filter(ImageFilter.GaussianBlur(r*0.05))
    im.paste(Image.new('RGBA',(W,H),(20,70,120,255)),(0,0),rim)
    # bright caustic glow inside the bottom
    cg=Image.new('L',(W,H),0); cd=ImageDraw.Draw(cg)
    cd.ellipse([cx-r*0.5,cy+r*0.25,cx+r*0.5,cy+r*0.8],fill=150)
    cg=cg.filter(ImageFilter.GaussianBlur(r*0.15))
    im=Image.alpha_composite(im,Image.composite(Image.new('RGBA',(W,H),(255,255,255,255)),Image.new('RGBA',(W,H),(255,255,255,0)),cg))
    # highlight crescent top-left
    hl=Image.new('L',(W,H),0); hd=ImageDraw.Draw(hl)
    hd.ellipse([cx-r*0.62,cy-r*0.7,cx-r*0.05,cy-r*0.25],fill=240)
    hl=hl.filter(ImageFilter.GaussianBlur(r*0.04))
    im=Image.alpha_composite(im,Image.composite(Image.new('RGBA',(W,H),(255,255,255,255)),Image.new('RGBA',(W,H),(255,255,255,0)),hl))
    return im.resize((w,h),Image.LANCZOS)
droplet().save('droplet.png')
lens(128,128).save('lensdrop.png')
lens(64,192,True).save('lensdrip.png')
# preview on a sea-coloured background
bg=Image.new('RGBA',(420,220),(40,120,170,255))
bg.alpha_composite(droplet().resize((128,128)),(10,40))
bg.alpha_composite(lens(128,128),(160,40))
bg.alpha_composite(lens(64,192,True),(320,10))
bg.save('preview.png')
print('ok')
