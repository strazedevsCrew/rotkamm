"""Species and crown size for the trees found by baumstand.py. baumproben.json holds stands
identified by eye in the 20 cm photo (x, y, 1 = conifer); a logistic model on the crown
texture (kronen.py) extends them to the whole survey. Writes geo/cache/baeume.npy:
x, y (UTM), height, crown radius, conifer share, light, blue."""
from base import *
from flaechen import X0,Y0
from scipy.spatial import cKDTree
def features(F,idx):
    a=F.copy();a[:,4:9]=np.log(np.maximum(a[:,4:9],.004));a[:,0]=np.log(np.maximum(a[:,0],12))
    a=np.nan_to_num(a,nan=-5.,posinf=3,neginf=-5);group=a[idx].mean(axis=1)
    return np.c_[a,group]
def fit(X,y,w,reg=.02):
    beta=np.zeros(X.shape[1])
    for _ in range(25):
        p=1/(1+np.exp(-np.clip(X@beta,-30,30)));g=X.T@(w*(p-y))+reg*len(y)*beta;H=(X.T*(w*p*(1-p)))@X+reg*len(y)*np.eye(len(beta));beta-=np.linalg.solve(H,g)
    return beta
def main():
    d=np.load(CACHE/'baum_roh.npz');i,j,h,f,ok=[d[k] for k in('i','j','h','f','valid')]
    rng=np.random.default_rng(4711)
    xy=np.c_[i+.5,j+.5]+rng.uniform(-.42,.42,(len(i),2));tree=cKDTree(xy)
    near,idx=tree.query(xy,k=12,workers=8)
    X=features(np.load(CACHE/'kronen.npy'),idx[:,:9])
    P=json.loads((SRC/'baumproben.json').read_text());sel=[];y=[];g=[]
    for n,(a,b,c) in enumerate(P):
        k=[q for q in tree.query_ball_point([a-X0,b-Y0],13) if h[q]>7 and ok[q]];sel+=k;y+=[c]*len(k);g+=[n]*len(k)
    sel,y,g=map(np.array,(sel,y,g));mu,sd=X[sel].mean(0),X[sel].std(0)+1e-6;Z=np.c_[(X-mu)/sd,np.ones(len(X))]
    w=np.where(y==1,.5/y.mean(),.5/(1-y.mean()))
    hit=[]
    for n in range(len(P)):
        t=g==n
        if t.sum():hit.append(((Z[sel[t]]@fit(Z[sel[~t]],y[~t],w[~t])>0)==y[t]).mean())
    print('Probe fuer Probe geprueft: Baeume richtig',np.mean(hit).round(3),'Bestaende richtig',np.mean(np.array(hit)>.5).round(3))
    share=1/(1+np.exp(-np.clip(Z@fit(Z[sel],y,w),-12,12)))
    share=.5*share+.5*np.median(share[idx[:,:9]],axis=1)
    share=np.where(h<5,share*.5,share)
    share[~ok]=.5+.3*np.sin(xy[~ok,0]*.011)*np.cos(xy[~ok,1]*.017)
    space=near[:,1:5].mean(axis=1)
    radius=np.clip(.62*space,.7,np.where(share>.5,1.1+.105*h,1.2+.19*h))
    out=np.c_[xy+[X0,Y0],h,radius,share,np.where(ok,f[:,0],62),np.where(ok,f[:,2],.02)]
    np.save(CACHE/'baeume.npy',out);print(len(out),'Nadel',(share>.5).mean().round(3),'unsicher',((share>.3)&(share<.7)).mean().round(3))
if __name__=='__main__':main()
