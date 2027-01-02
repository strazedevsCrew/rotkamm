"""Texture of every crown in the 40 cm photo and the height model, input for the species."""
from base import *
from flaechen import X0,Y0
from scipy.ndimage import gaussian_filter,uniform_filter
from concurrent.futures import ThreadPoolExecutor
def main():
    d=np.load(CACHE/'baum_roh.npz');i,j,h=d['i'],d['j'],d['h']
    A=np.load(CACHE/'luft40.npy',mmap_mode='r');c=np.load(CACHE/'canopy.npy',mmap_mode='r')
    F=np.zeros((len(i),16),'f')
    def block(k):
        bj,bi=k;m=30
        take=np.flatnonzero((i//1000==bi)&(j//1000==bj))
        if not len(take):return
        y0,x0=max(0,bj*2500-m),max(0,bi*2500-m);y1,x1=min(17500,bj*2500+2500+m),min(20000,bi*2500+2500+m)
        a=np.asarray(A[y0:y1,x0:x1]).astype('f');L=a.mean(axis=2)
        v=((j[take]+.5)*2.5-.5-y0).round().astype(int).clip(0,y1-y0-1);u=((i[take]+.5)*2.5-.5-x0).round().astype(int).clip(0,x1-x0-1)
        out=[];w=15
        mean=uniform_filter(L,w);out.append(mean[v,u])
        for ch in range(3):out.append(uniform_filter(a[:,:,ch],w)[v,u]/np.maximum(mean[v,u],8))
        last=L
        for s in(.7,1.4,2.8,5.6):
            g=gaussian_filter(L,s);out.append(np.sqrt(uniform_filter((last-g)**2,w)[v,u])/np.maximum(mean[v,u],8));last=g
        out.append(uniform_filter((L<.55*mean).astype('f'),w)[v,u])
        yy,xx=max(0,bj*1000-12),max(0,bi*1000-12);z=np.asarray(c[yy:bj*1000+1012,xx:bi*1000+1012]).astype('f')*.25
        q=(j[take]-yy,i[take]-xx)
        for r in(3,5,7,11):out.append(z[q]-uniform_filter(z,r)[q])
        sd=np.sqrt(np.maximum(0,uniform_filter(z*z,9)-uniform_filter(z,9)**2));out.append(sd[q]);lap=np.abs(z-uniform_filter(z,3));out.append(uniform_filter(lap,9)[q])
        out.append(h[take]);F[take]=np.stack(out,axis=1)
    with ThreadPoolExecutor(6) as p:list(p.map(block,[(a,b) for a in range(7) for b in range(8)]))
    np.save(CACHE/'kronen.npy',F);print(F.shape,np.isfinite(F).all())
if __name__=='__main__':main()
