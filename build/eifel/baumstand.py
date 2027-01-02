"""Every tree of the survey: crown tops of the 1 m surface model, species from the photo.
Writes geo/cache/baeume.npy with x, y, height, crown radius, conifer share and light (UTM metres)."""
from base import *
from flaechen import photo,X0,Y0,W,HH
from scipy.ndimage import gaussian_filter,maximum_filter,uniform_filter
def main():
    c=np.load(CACHE/'canopy.npy').astype('f')*.25
    cover=np.load(CACHE/'flaechen.npy');house=gaussian_filter((cover[:,:,3]>40).astype('f'),1.2)>.12
    rgb=photo().astype('f');light=rgb.mean(axis=2)
    green=(2*rgb[:,:,1]-rgb[:,:,0]-rgb[:,:,2])/np.maximum(light,12)
    # Only what is green or dark is a plant. Lamp posts, stands, cars and roofs stay out.
    plant=(green>.03)|(light<70)
    c=np.where(house|~plant,0,c)
    s=gaussian_filter(c,.62)
    # The window grows with the height: crowns of a 25 m spruce are about 5 m wide.
    found=np.zeros_like(c,bool)
    for low,high,size in((1.6,5.,3),(5.,13.,3),(13.,21.,5),(21.,60.,5)):
        top=maximum_filter(s,size)
        found|=(s>=top-1e-4)&(s>low)&(s<=high)
    j,i=np.nonzero(found);h=np.minimum(c[j,i]+.3,41.)
    # Plateaus of the quantised heights give neighbours the same value: keep one per crown.
    order=np.argsort(-h);used=np.zeros_like(found);keep=np.zeros(len(h),bool)
    reach=np.where(h<5,1,np.where(h<15,1,2))
    for k in order:
        r=reach[k];y,x=j[k],i[k]
        if used[max(0,y-r):y+r+1,max(0,x-r):x+r+1].any():continue
        used[y,x]=True;keep[k]=True
    j,i,h=j[keep],i[keep],h[keep]
    # Conifers: dark, bluish and rough. Broadleaved crowns are brighter and smoother.
    L=uniform_filter(light,3);G=uniform_filter(green,3);B=uniform_filter((rgb[:,:,2]-rgb[:,:,0])/np.maximum(light,12),3)
    rough=np.sqrt(np.maximum(0,uniform_filter(s*s,7)-uniform_filter(s,7)**2))/np.maximum(4,uniform_filter(s,7))
    f=np.c_[L[j,i],G[j,i],B[j,i],rough[j,i]]
    valid=rgb.sum(axis=2)[j,i]>20
    for k,n in enumerate(('hell','gruen','blau','rauh')):print(n,np.percentile(f[valid,k],[5,25,50,75,95]).round(3))
    near=np.zeros(len(h));np.savez(CACHE/'baum_roh.npz',i=i,j=j,h=h,f=f,valid=valid)
    print('Baeume',len(h),'Hoehe',np.percentile(h,[5,25,50,75,95]))
if __name__=='__main__':main()
