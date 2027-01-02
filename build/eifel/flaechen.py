"""Land cover of the real surroundings in a 1 m grid: roads, car parks, gravel, fields.
Lines and areas come from OpenStreetMap (umgebung.json), the rest from the survey photo.
Rows grow to the north like every grid in geo/cache. Writes geo/cache/flaechen.npy
with four layers 0..255: asphalt, gravel, bare field, building."""
from base import *
from rasterio.features import rasterize
from rasterio.transform import Affine
from scipy.ndimage import gaussian_filter
import shapely
X0,Y0=351000,5577000
W,HH=8000,7000
WIDTH=dict(motorway=10,primary=7.6,primary_link=5.5,secondary=6.6,tertiary=5.8,unclassified=4.8,residential=5.2,living_street=4.8,
    service=3.8,track=2.9,footway=1.7,path=1.3,cycleway=2.,pedestrian=4.,steps=1.4,raceway=11.,bridleway=1.6,road=5.)
HARD={'asphalt','paved','concrete','paving_stones','sett','cobblestone','concrete:plates','chipseal'}
LOOSE={'gravel','fine_gravel','compacted','unpaved','pebblestone','dirt','ground','earth','clay','stone','grass_paver'}
def items():return json.loads((SRC/'umgebung.json').read_text('utf8'))
def polygon(o):
    if 'ringe' in o:
        lines=[shapely.LineString(r) for role,r in o['ringe'] if role!='inner' and len(r)>1]
        inner=[shapely.Polygon(r) for role,r in o['ringe'] if role=='inner' and len(r)>3]
        full=shapely.union_all(list(shapely.polygonize([shapely.node(shapely.union_all(lines))]).geoms)) if lines else None
        for q in inner:full=full.difference(shapely.make_valid(q))
        return full
    if o.get('zu'):return shapely.make_valid(shapely.Polygon(o['p']))
def surface(t):
    s=t.get('surface')
    if s in HARD:return 0
    if s in LOOSE:return 1
    if s=='grass':return None
    if t.get('highway') in('track','path','bridleway'):return 0 if t.get('tracktype')=='grade1' else 1
    return 0
def collect():
    hard=[];loose=[];field=[];soft=[]
    ring=shapely.LineString(json_route())
    for o in items():
        t=o['t']
        if t.get('tunnel') in('yes','culvert') :continue
        kind=t.get('highway')
        if kind in WIDTH and 'p' in o and len(o['p'])>1:
            line=shapely.LineString(o['p']);k=surface(t)
            if kind=='raceway' and ring.hausdorff_distance(line)>=0 and line.within(ring.buffer(6)):continue
            try:w=float(t['width'].split()[0].replace(',','.'))
            except (KeyError,ValueError):w=WIDTH[kind]
            if k is None:continue
            shape=shapely.Polygon(o['p']).buffer(0) if t.get('area')=='yes' and o.get('zu') else line.buffer(w/2,cap_style='flat',join_style='round')
            (hard,loose)[k].append(shape)
        elif t.get('amenity') in('parking','fuel') or t.get('landuse') in('garages','farmyard') or t.get('amenity')=='parking_space':
            p=polygon(o)
            if p is None:continue
            k=surface(t) if t.get('surface') else None
            # Car parks without a stated surface are decided by the photo.
            if k is not None:(hard,loose)[k].append(p)
            soft.append(p)
        elif t.get('landuse') in('industrial','commercial','retail','residential','raceway') or t.get('man_made')=='bridge':
            p=polygon(o)
            if p is not None:soft.append(p)
        elif t.get('landuse')=='farmland':
            p=polygon(o)
            if p is not None:field.append(p)
    return hard,loose,field,soft
def json_route():
    d=json.loads((SRC/'route.json').read_text('utf8'));tf=Transformer.from_crs(4326,25832,always_xy=True).transform
    return [tf(x,y) for w in d['ways'] for x,y in w['points'][:-1]]
def raster(shapes,fine=2):
    shapes=[s for s in shapes if s is not None and not s.is_empty]
    out=np.zeros((HH,W),'f')
    if not shapes:return out
    a=rasterize(shapes,out_shape=(HH*fine,W*fine),transform=Affine(1/fine,0,X0,0,1/fine,Y0),dtype='u1',default_value=1)
    return a.reshape(HH,fine,W,fine).mean(axis=(1,3),dtype='f')
def photo():
    f=CACHE/'luft1.npy'
    if f.exists():return np.load(f,mmap_mode='r')
    from PIL import Image
    Image.MAX_IMAGE_PIXELS=None
    a=np.load(CACHE/'luft40.npy',mmap_mode='r')
    out=np.stack([np.asarray(Image.fromarray(np.ascontiguousarray(a[:,:,c])).resize((W,HH),Image.BOX)) for c in range(3)],axis=2)
    np.save(f,out);return out
def main():
    rgb=photo().astype('f');r,g,b=rgb.transpose(2,0,1)
    light=rgb.mean(axis=2);canopy=np.load(CACHE/'canopy.npy').astype('f')*.25
    green=(2*g-r-b)/np.maximum(light,12);warm=(r-b)/np.maximum(light,12)
    smoothed=lambda a,s:gaussian_filter(a,s)
    hard,loose,field,soft=collect();print('Flaechen',len(hard),len(loose),len(field),len(soft))
    H1,L1,F1,S1=[raster(k) for k in (hard,loose,field,soft)]
    built=np.zeros((HH,W),'f')
    shapes=[p for o in items() if o['t'].get('building') for p in [polygon(o)] if p is not None]
    built=raster(shapes)
    near=np.clip(smoothed((np.maximum(H1,L1)>.3).astype('f'),9)*5,0,1)
    place=np.maximum(smoothed((S1>.5).astype('f'),2),near)
    low=smooth((2.6-canopy)/1.2)
    grey=smooth((.13-np.abs(smoothed(green,.7)))/.07)*smooth((.17-smoothed(warm,.7))/.08)*smooth((smoothed(light,.7)-62)/22)*low
    sand=smooth((.13-smoothed(green,.7))/.07)*smooth((smoothed(warm,.7)-.1)/.08)*smooth((smoothed(light,.7)-95)/25)*low
    # The photo may widen what the map knows, it never invents a road in a field.
    asphalt=np.maximum(H1,grey*smooth((place-.25)/.4))
    gravel=np.maximum(L1*(1-H1),sand*smooth((place-.25)/.4)*(1-asphalt))
    veg=smooth((smoothed(green,1.5)-.16)/.08)*low*(canopy<1)
    asphalt*=1-.85*veg*(H1<.5);gravel*=1-.6*veg
    dirt=smooth((.06-smoothed(green,2.5))/.06)*smooth((smoothed(light,2.)-80)/30)*(1-place)*(1-np.maximum(asphalt,gravel))*low*np.maximum(F1,.9*(canopy<.6))
    out=np.stack([smoothed(asphalt,.75),smoothed(gravel,.75),smoothed(dirt,1.5),built],axis=2)
    out=(np.clip(out,0,1)*255+.5).astype('u1');np.save(CACHE/'flaechen.npy',out)
    print('Anteile',(out>127).mean(axis=(0,1)).round(4))
if __name__=='__main__':main()
