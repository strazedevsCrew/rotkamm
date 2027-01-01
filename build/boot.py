"""Game boot plate rendered with the same vector mark and Barlow family as the HUD."""
from pathlib import Path
from PIL import Image,ImageFont,ImageDraw
P=Path(__file__).resolve().parents[1]/'game'/'assets'
im=Image.new('RGB',(1920,1080),'#09121b')
d=ImageDraw.Draw(im)
w=150
x=506
y=478
for co in [[(0,.64),(.34,0),(.48,0),(.14,.64)],[(.25,.64),(.59,0),(.71,0),(1,.64),(.83,.64),(.645,.25),(.41,.64)]]:
    d.polygon([(x+u*w,y+v*w) for u,v in co],fill='#e1ff3d')
font=ImageFont.truetype(str(P/'fonts'/'Barlow-BlackItalic.ttf'),135)
d.text((687,523),'ROTKAMM',font=font,anchor='lm',fill='#f7f9f8')
font=ImageFont.truetype(str(P/'fonts'/'Barlow-Medium.ttf'),30)
d.text((960,845),'Strecke wird geladen …',font=font,anchor='mm',fill='#afc0c8')
im.save(P/'startbild.png')

