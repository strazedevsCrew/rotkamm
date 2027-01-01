"""Generate all tileable PBR maps, art decals and lookup textures from numerical data."""
from pathlib import Path
import math
import numpy as np
from PIL import Image, ImageDraw, ImageFont
P = Path(__file__).resolve().parents[1]/'game'/'assets'
F = P/'surface'
r = np.random.default_rng(9548)
def img(a,name):
    x=Image.fromarray(np.uint8(np.clip(a,0,255)))
    x.save(F/(name+'.png'), compress_level=5)
def noise(n, m=None):
    if not m: m=n
    arr=r.standard_normal((n,m),dtype=np.float32)
    return np.asarray(Image.fromarray(np.tile(arr,(3,3))).resize((size,size),Image.Resampling.BICUBIC,box=(m,n,2*m,2*n)))
def normal(h,name,strength):
    x=(np.roll(h,1,1)-np.roll(h,-1,1))*strength
    y=(np.roll(h,-1,0)-np.roll(h,1,0))*strength
    p=127.5/np.sqrt(1+x*x+y*y)
    img(np.stack([127.5+x*p,127.5+y*p,127.5+p],axis=2),name+'_n')
def albedo(a,name): img(a,name+'_c')
def mono(a):return a[:,:,None]
def grid(n):
    global X,Y,size
    size=n
    Y,X=np.mgrid[0:n,0:n].astype('f')/n
def rgb(v): return np.array(v,dtype='f')
grid(1024)
fine=noise(1024)
grain=noise(560)*.7+noise(320)*.6
aggregate=np.minimum(1.7,np.maximum(-1.9,grain))
mask=np.maximum(0,(grain-.58))**.45
wear=noise(6)*2.5+noise(14)*1.6+noise(100)*1.2
fleck=np.maximum(0,fine-1.3)*18
tex=wear+aggregate*9+mask*14+fine*5+fleck+noise(120)*4
albedo(rgb([69,71,77])+mono(tex),'asphalt')
normal(aggregate*.62+mask*.5+fine*.23+wear*.02,'asphalt',.24)
img(188+wear*2-aggregate*16+fine*8,'asphalt_r')
# Macro moisture, washed-out patches and fine grit for physical changes in the rain.
macro=(noise(7)+.62*noise(13)+.29*noise(42)+.12*noise(102)+.055*noise(500))
img(np.stack([126+macro*32,128+noise(11,60)*8+noise(4,82)*20,125+noise(1000)*49],axis=2),'weather')
frost=noise(80)*4+noise(33)*6+noise(640)*6+noise(244)*9
cracks=noise(7)+noise(16)*.51+noise(40)*.31+noise(84)*.09
layer=noise(53,12)*.62+noise(130,20)*.4+noise(15,9)
lines=np.clip((.09-np.abs(cracks))/.075,0,1)
a=mono(noise(5)*6+cracks*6+layer*7+frost-lines*19)+rgb([116,111,105])
albedo(a,'granite')
normal(cracks*14+layer*6+frost*.052-lines*1.1,'granite',.25)
grass=noise(12)*8+noise(66)*9+noise(160)*10+noise(480)*13+noise(935)*9
lichen=np.clip(noise(6)+noise(9)*.3,0,1)
albedo(rgb([103,112,62])+mono(grass)+mono(lichen)*rgb([35,14,9]),'meadow')
normal(grass/20,'meadow',.26)
grid(512)
weft=(np.floor(X*40)+np.floor(Y*40))%4
switch=weft<2
weave=np.where(switch,np.sin(X*math.pi*40)**2,np.sin(Y*math.pi*40)**2)
threads=np.where(switch,np.sin(X*math.pi*480),np.sin(Y*math.pi*480))
albedo(rgb([12,14,16])+mono(weave*15+threads*2+switch*7+noise(450)*1.4),'carbon')
normal(weave*.4+threads*.025+switch*.13,'carbon',.32)
normal(noise(460)*.28+noise(256)*.21,'paint',.055)
normal(noise(400)*.2+noise(13)*.75+noise(123)*.31,'metal',.12)
normal(noise(88,20)*.8+noise(125,40)*.81+noise(36,9)+noise(460)*.16+noise(123)*.23,'wave',.36)
# Smooth noise with repeat borders for cloud density.
grid(256)
img(np.stack([noise(256)*44+128,noise(256)*48+128,noise(256)*45+128],axis=2),'field')
img(127.5+noise(16)*23+noise(8)*16+noise(28)*9+noise(72)*4,'cloudmask')
D=np.sqrt((X-.5)**2+(Y-.5)**2)*2
fall=np.clip(1-D**1.75,0,1)**1.4
img(np.stack([X*0+255]*3+[np.clip(1.15*fall*(1+noise(16)*.11+noise(6)*.18),0,1)*255],axis=2),'mist')
img(np.stack([X*0+255]*3+[np.maximum(0,1-D**2)**3*255],axis=2),'glint')
grid(512)
q=np.clip(1-((np.abs(X-.5)*2)**4+(np.abs(Y-.5)*2)**4),0,1)
img(np.stack([X*0]*3+[np.sqrt(q)*224],axis=2),'contact')
# Original motorsport lettering and circuit graphics.
LIME='#e4ff37'; DARK='#0e1920'; WHITE='#f6faf8'; RED='#ff4a24'
def font(sz,idx=0):
    return ImageFont.truetype(str(P/'fonts'/(['Barlow-BlackItalic.ttf','BarlowCondensed-BlackItalic.ttf','Barlow-Bold.ttf','BarlowCondensed-SemiBold.ttf'][idx])),sz)
def emblem(d,x,y,w,c):
    for co in [[(0,.78),(.34,.14),(.48,.14),(.14,.78)],[(.25,.78),(.59,.14),(.71,.14),(1,.78),(.83,.78),(.645,.39),(.41,.78)]]:
        d.polygon([(x+u*w,y+v*w) for u,v in co],fill=c)
def label(d,xy,string,sz,col,idx=0):
    d.text(xy,string,font=font(sz,idx),fill=col,anchor='mm')
for k,t,c,fc in [('start','ROTKAMM',DARK,WHITE),('title','SILBERSEE',LIME,DARK),('sponsor','VELA   /   MOTORS',DARK,WHITE),('flag','ROTKAMM',LIME,DARK)]:
    w,h=2048,256
    im=Image.new('RGB',(w,h),c)
    d=ImageDraw.Draw(im)
    if k=='start' or k=='flag':
        emblem(d,349,-8,277,LIME if k=='start' else DARK)
        label(d,(1143,116),t,202,fc)
    elif k=='title':
        label(d,(1024,113),t,197,fc)
    else:
        label(d,(1024,116),t,171,fc)
    for j in range(3):
        for off in [0,w-260]:
            x=off+j*69
            d.polygon([(x-80,h),(x+50,h),(x+183,0),(x+53,0)],fill=LIME if c==DARK else DARK)
    im.save(F/(k+'.png'))
for k in ['100','50','right','left','logo']:
    im=Image.new('RGB',(512,512),WHITE if k.isnumeric() else DARK)
    d=ImageDraw.Draw(im)
    if k.isnumeric():
        d.rectangle([2,2,509,509],outline=DARK,width=19)
        label(d,(256,225),k,327,DARK,1)
    elif k=='logo': emblem(d,40,52,432,LIME)
    else:
        d.polygon([(55,25),(247,25),(461,256),(247,487),(55,487),(260,256)],fill=LIME)
        if k=='left':im=im.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    im.save(F/(k+'.png'))
im=Image.new('RGB',(512,512),DARK)
emblem(ImageDraw.Draw(im),39,50,434,LIME)
im.save(P/'icon.png')
im.save(P.parent.parent/'build'/'rotkamm.ico',sizes=[(i,i) for i in [16,24,32,48,64,128,256]])
print('PBR surfaces, decals and circuit branding ready')
