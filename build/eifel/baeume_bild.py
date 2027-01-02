"""Python 3 + NumPy/Pillow. Stages: quellbilder, zweige, fern."""
import sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / 'geo/wald'
TMP = SRC / 'bau'
OUT = ROOT / 'game/assets/surface'
TMP.mkdir(exist_ok=True)
L = Image.Resampling.LANCZOS


def quellbilder():
    # Keep stem at bottom, tip at top for all scans.
    patches = {}
    for kind, grid in ((14, 2), (16, 2), (24, 3), (19, 3), ('pine', 1), ('fir', 1)):
        if grid > 1:
            base = SRC / ('LeafSet%03d' % kind)
            files = ['*Color*','*Opacity*','*NormalGL*']
            bounds = [(x*2048//3, y*2048//grid, (x+1)*2048//3, (y+1)*2048//grid)
                      for y in range(grid) for x in range(3)]
            if kind == 19:
                bounds = [(0, a, 2048, b) for a,b in [(100,580),(620,1260),(1290,2010)]]
        else:
            base = SRC / ('pine_sapling_medium' if kind == 'pine' else 'fir_tree_01')
            files = ['*twig_'+q+'*' for q in ('diff','alpha','nor_gl')]
            bounds = ([(5,10,218,450),(656,360,985,560)] if kind == 'pine'
                      else [(290,415,628,808),(659,467,970,855)])
        color,mask,norm = [Image.open(next(base.rglob(f))).convert('L' if i == 1 else 'RGB')
                           for i,f in enumerate(files)]
        for i,box in enumerate(bounds):
            rgb,a,n = [v.crop(box) for v in (color,mask,norm)]
            if kind == 'pine':
                binary = a.point(lambda x: 255 if x>40 else 0)
                data = np.asarray(binary)
                iy,ix = np.nonzero(data)
                index = np.argmin((iy-a.height//2)**2+(ix-a.width//2)**2)
                ImageDraw.floodfill(binary, (int(ix[index]),int(iy[index])), 127)
                a = Image.fromarray(np.where(np.asarray(binary)==127,np.asarray(a),0).astype('u1'))
            rect = a.getbbox()
            rgb,a,n = [v.crop(rect) for v in (rgb,a,n)]
            if kind == 19 or (kind == 'pine' and i):
                rgb,a,n = [v.transpose(Image.Transpose.ROTATE_270 if kind==19 else Image.Transpose.ROTATE_90) for v in (rgb,a,n)]
            size = (round(384*a.width/a.height),384)
            rgb,a,n = [np.asarray(v.resize(size,L)) for v in (rgb,a,n)]
            # Remove illumination cast, preserve leaf veins, damage and scan contrast.
            target = {14:[89,119,51],16:[91,111,46],24:[84,113,49],19:[52,79,56],
                      'fir':[56,83,54],'pine':[67,88,60]}[kind]
            c = rgb.astype(float) / np.maximum(1, rgb[a>128].mean(0))
            c = np.clip(c * target, 8, 205)
            patches[f'{kind}_{i}'] = np.dstack((c,a,n)).astype('u1')
    np.savez(TMP/'scans.npz', **patches)


def bleed(c, a, steps):
    # Extend edge texels before block compression and mip generation.
    v = np.dstack([c, (a>8).astype('u1')*255]).astype('u1')
    for _ in range(steps):
        for axis,shift in ((0,1),(0,-1),(1,1),(1,-1)):
            dst,src = (slice(1,None),slice(None,-1)) if shift==1 else (slice(None,-1),slice(1,None))
            p,q = (v[dst],v[src]) if not axis else (v[:,dst],v[:,src])
            np.copyto(p,q,where=p[:,:,3:]<q[:,:,3:])
    return v[:,:,:3]


def reduce_pair(color, normals, size):
    # Supersampled coverage, alpha-weighted normal and albedo.
    a = color.getchannel('A')
    n = normals.convert('RGB')
    n.putalpha(a)
    c,n = [np.array(x.resize(size,Image.Resampling.BOX)) for x in (color,n)]
    for v in (c,n):
        v[:,:,:3] = bleed(v[:,:,:3],c[:,:,3],4)
    return Image.fromarray(c), Image.fromarray(n[:,:,:3])


def store_pair(prefix,c,n):
    for suffix,img in (('c',c),('n',n)):
        path = OUT / ('wald_'+prefix+'_'+suffix+'.png')
        img.save(path,compress_level=4)
        print(path.name, path.stat().st_size)


def zweige():
    c,n = Image.new('RGBA',(4096,4096)), Image.new('RGB',(4096,4096))
    for k,data in enumerate(np.load(TMP/'karten.npy')):
        x,y = k%4*1024,k//4*1024
        rgba,norm = reduce_pair(Image.fromarray(data[:,:,:4]),Image.fromarray(data[:,:,4:]),(1024,1024))
        # Ambient attenuation under overlapping shoots, with brighter edges.
        density = np.array(rgba.getchannel('A').filter(ImageFilter.GaussianBlur(20)),dtype='f')/255.
        col = np.array(rgba)
        col[:,:,:3] = np.clip(col[:,:,:3]*(1.15-.36*density[:,:,None]),0,255)
        c.paste(Image.fromarray(col),(x,y))
        n.paste(norm,(x,y))
    for i,(folder,pattern,tint) in enumerate((
        ('fir_tree_01','*bark_*',[92,78,63]), ('Bark006','*',[115,111,100]),
        ('Bark012','*',[89,78,60]), ('pine_sapling_medium','*bark_*',[115,87,68]))):
        for normal in (False,True):
            suffix = ('NormalGL' if normal else 'Color') if folder.startswith('Bark') else ('nor_gl' if normal else 'diff')
            im = Image.open(next((SRC/folder).rglob(pattern+suffix+'*'))).convert('RGB').resize((1024,1024),L)
            a = np.array(im).astype(float)
            if normal:
                a[:,:,2] = 0
                if i == 1:
                    a[:,:,:2] = (a[:,:,:2]-128)*.42+128
            else:
                a = a / a.mean((0,1)) * tint
            tile = Image.fromarray(np.clip(a,0,255).astype('u1'))
            (n if normal else c).paste(tile,(1024*i,3072))
    store_pair('zweig',c,n)
    c.thumbnail((1024,1024))
    cover = Image.new('RGB',c.size,'#b3b3b3')
    cover.paste(c,mask=c.getchannel('A'))
    cover.save(TMP/'atlas.jpg',quality=95)


def fern():
    c,n = Image.new('RGBA',(4096,4096)), Image.new('RGB',(4096,4096))
    for k in range(90):
        pair = [Image.open(TMP/f'bake{k}_{ch}.png') for ch in 'cn']
        rgba,norm = reduce_pair(*pair,(400,400))
        xy = (8+408*(k//9),8+408*(k%9))
        c.paste(rgba,xy)
        n.paste(norm,xy)
    store_pair('fern',c,n)
    assert sum(p.stat().st_size for p in OUT.glob('wald_*.png')) < 95_000_000


if __name__ == '__main__':
    {'quellbilder':quellbilder,'zweige':zweige,'fern':fern}[sys.argv[1]]()
