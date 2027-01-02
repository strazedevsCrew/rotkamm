"""Clumps of grass on the verge between kerb and guardrail. Trees: see wald.py."""
from streams import *

rng=np.random.default_rng(81593)
t=Track()
batches=[]
def register(k,p,height,width,shade,level):
    turn=rng.uniform(-np.pi,np.pi,len(p))
    entry=np.c_[k,godot(p),height,width,turn,shade,level].astype('f')
    print("Instances",len(entry),dict(zip(*np.unique(entry[:,0],return_counts=True))))
    batches.append(entry)
def margins():
    for sign in (-1,1):
        ids=np.arange(0,t.n,1)
        rail=t.ex[ids,1 if sign<0 else 2]
        width=t.ex[ids,0]+.43+.58*t.ex[ids,3 if sign<0 else 4]
        edge=width+rng.random(len(ids))*np.maximum(.01,rail-width-.35)
        keep=(edge>width)&(edge<rail-.39)&(np.minimum(t.s,TARGET-t.s)>131)&(rng.random(len(ids))<.72)
        p=t.at(ids[keep],sign*edge[keep],-.067)
        size=rng.uniform(.29,.64,len(p))
        register(np.full(len(p),2),p,size,size*1.63,rng.uniform(.68,1.18,len(p)),np.zeros(len(p)))
# The trees come from wald.py, one for every crown of the survey.
margins()
entries=np.vstack(batches)
entries=entries[np.lexsort((np.floor(entries[:,1]/157.),np.floor(entries[:,3]/157.),entries[:,0]))]
entries.astype('<f4').tofile(CACHE/'forest.f32')
print("Total",entries.shape,'levels',np.unique(entries[:,-1],return_counts=True))

