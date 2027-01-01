"""Racing suit and helmet of the driver: the crew's texture in the driver's colours.
Writes game/assets/surface/fahrer_farbe.jpg"""
from pathlib import Path
import numpy as np
from PIL import Image
ROOT=Path(__file__).resolve().parents[1]
rgb=np.asarray(Image.open(ROOT/'game/assets/models/mechaniker_crew_farbe.jpg').convert('RGB')).astype(np.float32)/255.
r,g,b=rgb[...,0],rgb[...,1],rgb[...,2]
# How much of the signal yellow is in a pixel, from 0 in the navy cloth to 1.
w=np.clip((np.minimum(r,g)-b-.04)/.52,0,1)
shade=np.clip(g/.94,0,1.1)
orange=np.array([.96,.30,.07],np.float32)
base=np.stack((r,g,b),-1)
out=base*(1-w[...,None])+orange*shade[...,None]*w[...,None]
# The crew's second line on the chest is not for the driver.
H=rgb.shape[0]/1000.
y0,y1,x0,x1=[int(v*H) for v in (410,455,482,556)]
cut=w[y0:y1,x0:x1,None]>.12
out[y0:y1,x0:x1]=np.where(cut,np.median(rgb[y0:y1,x0:x1].reshape(-1,3),0),out[y0:y1,x0:x1])
Image.fromarray((np.clip(out,0,1)*255).astype('u1')).save(ROOT/'game/assets/surface/fahrer_farbe.jpg',quality=92)
