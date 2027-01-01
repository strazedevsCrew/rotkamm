"""Parametric fir and larch twig atlases. Alpha-tested detail for the nearest trees."""
import math,random
from pathlib import Path
from PIL import Image,ImageDraw
P=Path(__file__).resolve().parents[1]/'game'/'assets'/'surface'
def texture(name,base):
    random.seed(192)
    im=Image.new("RGBA",(512,768),(0,0,0,0))
    draw=ImageDraw.Draw(im)
    def col(k):return tuple(min(255,round(a*k)) for a in base)+(255,)
    def twig(x,y,angle,length,level,k):
        dx=math.sin(angle);dy=-math.cos(angle)
        x1=x+length*dx;y1=y+length*dy
        draw.line((x,y,x1,y1),col(k*.68),width=[2,4,10][level])
        if level==0:
            for j in range(25):
                s=(j+.06)/25
                a=angle+random.choice([-1,1])*random.uniform(.26,1.14)
                r=random.uniform(4.5,17.)*(1-.66*s)
                fx=x+length*s*dx;fy=y+length*s*dy
                draw.line((fx,fy,fx+r*math.sin(a),fy-r*math.cos(a)),col(k*random.uniform(.71,1.51)),width=random.choice([2,3,4]))
            return
        n=8 if level==1 else 19
        for sign in (-1,1):
            for i in range(n):
                u=(i+random.uniform(0.,.78))/n
                a=angle+sign*random.uniform(.63,1.26)
                ll=length*(1-u*.842)*random.uniform(.217,.356) if level==2 else length*random.uniform(.18,.36)*(1-u*.61)
                twig(x+length*u*dx,y+length*u*dy,a,ll,level-1,k*random.uniform(.89,1.3))
    twig(255,755,.0,697.,2,.841)
    twig(255,733,-.132,590,2,.859)
    twig(255,683,.148,530,2,.936)
    im.save(P/(name+'.png'))
texture("fir",(43,90,66))
texture("amber",(185,110,33))
