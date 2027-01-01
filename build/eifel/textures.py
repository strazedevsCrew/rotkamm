"""Parametric game textures. Unique sector plates, stencils, distance markers and foliage."""
from pathlib import Path
import math,random
import numpy as np
from PIL import Image,ImageDraw,ImageFont
root=Path(__file__).resolve().parents[2]
assets=root/'game'/'assets'
out=assets/'surface'
def font(size,face='BarlowCondensed-BlackItalic'):
    return ImageFont.truetype(str(assets/'fonts'/(face+'.ttf')),size)
def title(draw,text,xy,sz,limit,color='white',face='BarlowCondensed-BlackItalic'):
    f=font(sz,face)
    if f.getlength(text)>limit:f=font(max(8,int(sz*limit/f.getlength(text))),face)
    x,y=xy
    a,b,c,d=f.getbbox(text)
    draw.text((x-(a+c)/2,y-(b+d)/2),text,fill=color,font=f)
sectors=[row.split('|')[1].strip().upper() for row in (assets/'eifel'/'sectors.dat').read_text('utf8').splitlines()]
# The sector and kilometre plates use one shared sheet. Leave space between
# panels for mip filtering on small and oblique road signs.
atlas=Image.new("RGB",(2048,2048),(14,22,25))
d=ImageDraw.Draw(atlas)
for i in range(64):
    x=i%4*512
    y=i//4*128
    d.rounded_rectangle((x+4,y+4,x+507,y+123),9,fill='#142028',outline='#e3e3d8',width=4)
    if i<len(sectors):
        d.polygon([(x+20,y+103),(x+40,y+24),(x+59,y+24),(x+39,y+103)],'#e4ff3c')
        title(d,sectors[i],(x+278,y+64),65,404,'#f1f5ee','BarlowCondensed-SemiBold')
    else:
        d.rectangle((x+10,y+9,x+502,y+118),'#ecede5')
        title(d,str(i-len(sectors)+1)+'   KM',(x+259,y+63),109,422,'#161c1d','Barlow-Bold')
atlas.save(out/'ring_tafeln.png')
for key,text,sub,color in [('ring_start','NORDSCHLEIFE','T13    /    NÜRBURGRING','#c71828'),('ring_green','EIFEL','20,832   KM','#154234'),('ring_gate','GRÜNE HÖLLE','NORDSCHLEIFE','#141b21')]:
    sheet=Image.new("RGB",(2048,256),color)
    b=ImageDraw.Draw(sheet)
    for k in range(3):
        q=60+k*55
        b.polygon([(q,210),(q+63,44),(q+100,44),(q+37,210)],'#e7f638' if k==0 else '#fcfcf7')
    title(b,text,(849,129),205,1120,'#f7f6ec')
    b.line((1451,54,1451,205),fill=(234,222,215),width=3)
    title(b,sub,(1740,129),72,489,'#f7f7ea','BarlowCondensed-SemiBold')
    sheet.save(out/(key+'.png'))
rng=random.Random(8261)
a=Image.new('L',(768,4096))
d=ImageDraw.Draw(a)
for i,t in enumerate(['63','EI FEL','AUF GEHT’S','NORD','RING','VANTA','24 H','GT','HOHE ACHT','P1','ALLES GUTE','2026','TEAM 8','APEX','EINS','VOLLGAS','HERZ','GUTE FAHRT','MOTORSPORT','T13','ZIEL','194','KURVE','WIR','EIFEL !','7','ICH WAR HIER','3  2  1','RUNDE','PILOT','RACE','JETZT']):
    y=i*128+63
    title(d,t,(384,y),rng.randint(82,121),672,255,rng.choice(['Barlow-Bold','BarlowCondensed-SemiBold','Barlow-BlackItalic']))
    if i%3==0:
        for j in [-1,1]:
            x=384+j*274
            d.line([(x-j*30,y-32),(x+j*22,y),(x-j*30,y+32)],fill=220,width=8)
    if i%5==1:d.line((145,y+49,605,y+41),fill=219,width=6)
a.save(out/'ring_kreide.png')
leaves=Image.new('RGBA',(512,512),(55,91,36,0))
d=ImageDraw.Draw(leaves)
def limb(x,y,theta,size,steps):
    a=math.cos(theta);b=math.sin(theta)
    d.line((x,y,x+a*size,y+b*size),fill=(71,69,34,255),width=max(1,steps*2))
    if steps:
        for j in range(7):
            t=.11+j*.133
            limb(x+size*t*a,y+b*size*t,theta+(-1 if j%2 else 1)*rng.uniform(.68,1.26),size*rng.uniform(.28,.47)*(1.08-t*.4),steps-1)
        return
    for j in range(11):
        t=rng.random()*1.08
        rot=theta+rng.uniform(-1.39,1.39)
        X=x+size*a*t;Y=y+size*b*t
        s=rng.uniform(7.7,18.3)
        f=rng.uniform(.68,1.36)*(.99+.27*math.cos(theta))
        col=(int(f*72),int(f*117),int(f*45),255)
        U=s*math.cos(rot);V=s*math.sin(rot)
        d.polygon([(X,Y),(X+.48*U-.4*V,Y+.48*V+.4*U),(X+1.15*U,Y+1.15*V),(X+.48*U+.4*V,Y+.48*V-.4*U)],fill=col)
for theta in [-.44,-.13,.14,.41]:limb(253,499,-math.pi/2+theta,rng.uniform(302,395),3)
leaves.save(out/'ring_buche.png')
print("Textures written",len(sectors))

