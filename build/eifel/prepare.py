"""Read the referenced LVermGeoRP survey tiles (ETRS89, UTM 32N) in metres.
Rasters use increasing North with increasing row. DGM is ground, DOM is canopy.
The DOP20 raster is used for classification and locating road edges.
"""
import numpy as np
from pathlib import Path
import rasterio, sys
from rasterio.enums import Resampling
ROOT=Path(__file__).resolve().parents[2]
geo=ROOT/'geo'
cache=geo/'cache'
cache.mkdir(parents=True,exist_ok=True)
def load_height():
    for key in ['dgm1','dom1']:
        area=np.zeros((7000,8000),np.float32)
        for file in sorted((geo/key).glob('*.tif')):
            x,y=[int(s) for s in file.stem.split('_')]
            with rasterio.open(file) as src:
                assert src.width==src.height==1000
                assert src.bounds.left==x*1000 and src.bounds.bottom==y*1000
                patch=src.read(1)[::-1]
            i=(x-351)*1000;j=(y-5577)*1000
            area[j:j+1000,i:i+1000]=patch
        print(key,area.min(),area.max(),int((area<=0.).sum()))
        if key=='dgm1':
            assert np.min(area)>100
            ground=area
            np.save(cache/'ground.npy',area)
        else:
            np.save(cache/'canopy.npy',np.clip((area-ground)*4,0,255).astype('u1'))
def ortho():
    layers=cache/'layers'
    layers.mkdir(exist_ok=True)
    for f in sorted((geo/'dop20').glob('*.jp2')):
        if (layers/(f.stem+'.npy')).exists():continue
        x,y=[int(s) for s in f.stem.split('_')]
        with rasterio.Env(GDAL_NUM_THREADS='2',OPJ_NUM_THREADS='2'):
            with rasterio.open(f) as src:
                assert src.width==src.height==10000
                assert src.bounds.left==x*1000 and src.bounds.bottom==y*1000
                arr=src.read()
        patch=arr.transpose(1,2,0)[::-1]
        np.save(layers/(f.stem+'.npy'),patch.copy())
        print(f.name,int(patch.mean()))
    print('Orthophoto survey tiles',len(list(layers.glob('*.npy'))))
if __name__=='__main__':
    if 'ortho' not in sys.argv:load_height()
    if 'ground' not in sys.argv:ortho()

