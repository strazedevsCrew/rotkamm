"""Store the instancing buffers grouped by terrain tile and viewing distance."""
from streams import *
data=np.fromfile(CACHE/'forest.f32','<f4').reshape(-1,9)
out=Writer('stands')
def emit(kind,zone,xz,array,size):
    tile=np.floor(xz/size).astype('i')
    key=tile[:,0]*2048+tile[:,1]
    order=np.argsort(key,kind='stable')
    for indices in np.split(order,np.flatnonzero(np.diff(key[order]))+1):
        block=array[indices]
        if not len(block):continue
        out.f.write(struct.pack('<II',kind,zone))
        out.block(block)
        out.wrote+=1
        out.faces+=len(block)
k,x,y,z,height,width,theta,hue,level=data.T
a=np.cos(theta)*width
b=np.sin(theta)*width
zeros=np.zeros(len(data),dtype='f')
red=hue*np.where(k==1,.895+.159*np.sin(theta),.931)
blue=hue*np.where(k==1,.771+.175*np.sin(theta),.985)
color=np.c_[red,hue,blue,np.ones(len(data))]
array=np.c_[a,zeros,b,x,zeros,height,zeros,y,-b,zeros,a,z,color].astype('f')
t=Track()
fence=np.load(CACHE/'zaun.npy')
proximity=t.tree.query(np.c_[x,-z],workers=4)[0]
# Compact cells in the first band keep the number of full branch meshes
# low. Tree coverage and survey-based sizes stay constant at every quality.
level=np.where((k<2)&(level==0)&(proximity>111.),1.,level)
for kind in (2,):
    # Reuse the same transform buffer in both detail bands.
    for zone,size in enumerate((69.,224.,342.)):
        take=(k==kind)&(level==zone)
        if take.sum()>0:emit(kind,zone,np.c_[x[take],z[take]],array[take],size)
for kind in (4,5):
    rows=[]
    for sig in (-1,1):
        ix=np.arange(0,t.n,5 if kind==5 else 3)
        side=int(sig>0);tall=np.ones(len(ix))
        if kind==5:
            ix=ix[fence[ix,side,1]>0];tall=fence[ix,side,1]/3.54
        edge=t.ex[ix,1+side]+(fence[ix,side,0] if kind==5 else .175)
        p=t.at(ix,sig*edge,0.)
        if kind==5:p[:,2]=np.maximum(t.land(p[:,:2])-.05,p[:,2]-6)
        p=godot(p)
        x,y,z=p.T
        r=unit(godot(t.path[ix,6:9]))
        f=unit(godot(t.path[ix,3:6]))
        up=unit(np.cross(r,f))
        if kind==5:up=np.tile([0.,1.,0.],(len(ix),1))
        up=up*tall[:,None]
        if kind==5:r*=sig;f*=sig
        rows.append(np.column_stack([r[:,0],up[:,0],-f[:,0],x,r[:,1],up[:,1],-f[:,1],y,r[:,2],up[:,2],-f[:,2],z]).astype('f'))
    arr=np.vstack(rows)
    emit(kind,0,arr[:,[3,11]],arr,176.)
out.finish()
