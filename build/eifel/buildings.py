"""Triangulate the official LVermGeoRP LoD2 building shells.
Retain wall and roof planes in UTM, including courtyard openings.
"""
from streams import *
from lxml import etree as ET
import shapely
from flaechen import X0,Y0,items
PHOTO=np.load(CACHE/'luft40.npy',mmap_mode='r')
t=Track()
rng=np.random.default_rng(6259)
def poly3(plane):
    rings=[]
    for ring in plane.iterfind(".//{*}posList"):
        pts=np.fromstring(ring.text,dtype=np.float64,sep=' ').reshape(-1,3)
        if norm(pts[-1]-pts[0])<.0001:pts=pts[:-1]
        if len(pts)<3:continue
        pts-=[E,N,H]
        pts[:,:2]*=t.scale
        rings.append(pts)
    return rings
def tri_face(rings):
    a=rings[0]-rings[0][0]
    normal=np.cross(a[:-1],a[1:]).sum(axis=0)
    if norm(normal)<.00001:return None
    normal=unit(normal)
    # Plane coordinates for windows and triangulation.
    e=np.cross([0.,0.,1.],normal)
    if norm(e)<.001:e=np.array([1.,0.,0.])
    e=unit(e)
    v=unit(np.cross(normal,e))
    xyz=np.vstack(rings)
    uv=xyz@np.c_[e,v]
    uv-=uv[:1].copy()
    a2=uv[:,0];b2=uv[:,1]
    tri=None
    if len(xyz)==3:tri=np.array([[0,1,2]])
    elif len(xyz)==4:
        d=roll(uv,1)-uv
        signs=d[:,0]*roll(d[:,1],1)-d[:,1]*roll(d[:,0],1)
        if (signs<=.00001).all() or (signs>=-.00001).all():tri=np.array([[0,1,2],[0,2,3]])
    if tri is None:
        lists=np.split(uv,np.cumsum(list(map(len,rings)))[:-1])
        try:
            polygon=shapely.Polygon(lists[0],lists[1:])
            if not polygon.is_valid:polygon=shapely.make_valid(polygon)
            points=shapely.constrained_delaunay_triangles(polygon)
            coords=shapely.get_coordinates(points)
            if not coords.size:return None
            coords=coords.reshape(-1,4,2)[:,:3]
            tri=cKDTree(uv).query(coords)[1]
            cross=np.cross(xyz[tri[:,1]]-xyz[tri[:,0]],xyz[tri[:,2]]-xyz[tri[:,0]])@normal
            tri[cross<0]=tri[cross<0,::-1]
            tri=tri[np.abs(cross)>.00001]
        except shapely.GEOSException:
            return None
    if not len(tri):return None
    return xyz,tri,normal,uv

def roof_photo(roofs):
    """Real colour of the roof from the survey photo: bright half of the pixels, without the shaded side."""
    found=[]
    for r in roofs:
        p=r[:,:2]/t.scale+[E-X0,N-Y0];lo=np.floor(p.min(axis=0)/.4).astype(int);hi=np.ceil(p.max(axis=0)/.4).astype(int)
        if (lo<0).any() or hi[0]>=PHOTO.shape[1] or hi[1]>=PHOTO.shape[0] or np.prod(hi-lo)>1e6:continue
        step=max(1,int((hi-lo).max()//60));x,y=np.meshgrid(np.arange(lo[0],hi[0]+1,step),np.arange(lo[1],hi[1]+1,step));g=shapely.make_valid(shapely.Polygon(p/.4)).buffer(-1.2)
        m=shapely.contains_xy(g,x,y)
        if m.any():found.append(PHOTO[y[m],x[m]])
    if not found:return None
    c=np.vstack(found).astype('f');l=c.mean(axis=1)
    if len(c)<12:return None
    c=np.median(c[(l>=np.percentile(l,45))&(l<=np.percentile(l,92))],axis=0)/255.
    if c.max()<.02:return None
    c=np.maximum(c-np.array([.035,.045,.075]),.01)**2.2*.92;m=c.mean();c=m+(c-m)*1.45
    return np.clip(c,.012,.5)
CASTLE=np.array([354385.,5579205.])
def castle(put):
    """Ruin of the Nürburg: walls and round towers from OpenStreetMap, heights from the surface model."""
    C=np.load(CACHE/'canopy.npy',mmap_mode='r');stone=np.array([.30,.27,.225]);slate=np.array([.075,.08,.09])
    def height(p,r):
        i=(np.asarray(p)-[X0,Y0]).astype(int);return np.percentile(C[i[1]-r:i[1]+r+1,i[0]-r:i[0]+r+1],80)/4.
    def ring(c,r,z,n=28):
        a=np.arange(n)*2*np.pi/n;return np.c_[c[0]+r*np.cos(a),c[1]+r*np.sin(a),np.full(n,z)]
    def quad(a,b,z0,z1,normal,col,kind):
        L=norm(np.subtract(b,a)[:2]);xyz=np.array([[*a[:2],z0],[*b[:2],z0],[*b[:2],z1],[*a[:2],z1]]);put(xyz,np.array([[0,1,2],[0,2,3]]),normal,np.array([[0,0],[L,0],[L,z1-z0],[0,z1-z0]]),col,kind)
    def tower(c,r,z0,z1,cone):
        a=ring(c,r,0);n=len(a)
        for i in range(n):
            p,q=a[i],a[(i+1)%n];m=(p+q)/2-[*c,0];quad(p,q,z0,z1+(.9 if not cone and i%4<2 else 0),unit(np.array([m[0],m[1],0.])),stone,.45)
        if cone:
            e=ring(c,r+.45,z1-.1);tip=np.array([*c,z1+r*1.25])
            for i in range(n):
                p,q=e[i],e[(i+1)%n];xyz=np.array([p,q,tip]);put(xyz,np.array([[0,1,2]]),unit(np.cross(q-p,tip-p)),np.array([[0,0],[norm(q-p),0],[0,norm(tip-p)]]),slate,0.)
        else:
            e=ring(c,r,z1-.4);put(np.vstack([e,[[*c,z1-.4]]]),np.array([[i,(i+1)%n,n] for i in range(n)]),np.array([0,0,1.]),np.vstack([e,[[*c,0]]])[:,:2]-c,stone*.8,.45)
    for o in items():
        k=o['t'];p=np.array(o.get('p',[]),float).reshape(-1,2)
        if len(p)<2 or norm(p.mean(axis=0)-CASTLE)>85 or k.get('highway'):continue
        w=(p-[E,N])*t.scale
        if k.get('historic')=='ruins' and norm(p[0]-p[-1])<.1 and np.ptp(p[:,0])<13:
            c=(w.min(axis=0)+w.max(axis=0))/2;r=np.ptp(w,axis=0).mean()/2;keep='height' in k;g=t.land(np.vstack([c+[r,0],c-[r,0],c+[0,r],c-[0,r]]))
            tower(c,r,g.min()-1.5,g.mean()+(20. if keep else np.clip(height(p.mean(axis=0),2)*.8,6.5,9.5)),not keep)
        elif k.get('barrier') in('wall','city_wall') or k.get('historic') in('castle','ruins','citywalls'):
            for a,b in zip(w[:-1],w[1:]):
                L=norm(b-a)
                if L<.5:continue
                for j in range(max(1,int(L//4))):
                    f0=j/max(1,int(L//4));f1=(j+1)/max(1,int(L//4));u=a+(b-a)*f0;v=a+(b-a)*f1;side=np.array([-(b-a)[1],(b-a)[0]])/L*.55
                    g=t.land(np.vstack([u,v]));z0=g.min()-1.;z1=g.mean()+4.2+1.1*np.sin(u[0]*.35+u[1]*.21)
                    quad(u+side,v+side,z0,z1,np.array([*side/.55,0.]),stone,.45);quad(v-side,u-side,z0,z1,np.array([*-side/.55,0.]),stone,.45)
                    put(np.array([[*(u-side),z1],[*(v-side),z1],[*(v+side),z1],[*(u+side),z1]]),np.array([[0,1,2],[0,2,3]]),np.array([0,0,1.]),np.array([[0,0],[4,0],[4,1],[0,1.]]),stone,.45)
def create():
    count=0;skips=0
    positions=[];normals1=[];coords=[];coords2=[];faces=[];colors=[];points=0
    bounds=[];seen=set()
    for gml in sorted((GEO/'lod2').glob('*.gml')):
        for _,el in ET.iterparse(str(gml),events=('end',),tag='{*}cityObjectMember'):
            polys=[]
            ob=el.find('.//{*}Building')
            if ob is None:el.clear();continue
            key=next(iter(ob.attrib.values()),'')
            if key and key in seen:
                el.clear();continue
            seen.add(key)
            for typ in ['RoofSurface','WallSurface']:
                for wall in el.iterfind('.//{*}'+typ):
                    for plane in wall.iterfind('.//{*}Polygon'):
                        rings=poly3(plane)
                        if rings:polys.append((typ,rings))
            el.clear()
            if not polys:continue
            footprint=np.vstack([q[1][0] for q in polys])
            near=t.tree.query(footprint[:,:2])[0]
            if near.min()>943. or near.min()<8.9:continue
            if norm(footprint[:,:2].mean(axis=0)/t.scale+[E,N]-CASTLE)<85:continue
            count+=1
            base_z=np.min(footprint[:,2])
            roofs=[q[1][0] for q in polys if q[0]=='RoofSurface'];high=np.ptp(footprint[:,2]);level=all(np.ptp(r[:,2])<.5 for r in roofs)
            ground=np.ptp(footprint[:,0])*np.ptp(footprint[:,1]);hall=ground>900 or (level and ground>420)
            # Eifel villages are white and cream with slate and tiles, halls are grey and white sheet metal.
            wall_col=rng.choice([[.55,.56,.56],[.42,.44,.45],[.62,.62,.60],[.30,.33,.36],[.50,.48,.44]]) if hall else rng.choice([[.74,.72,.67],[.76,.75,.72],[.72,.66,.54],[.70,.69,.66],[.66,.58,.44],[.56,.54,.50],[.33,.23,.18],[.20,.21,.22]],p=[.24,.22,.14,.14,.09,.06,.06,.05])
            roof_col=rng.choice([[.082,.094,.1],[.12,.135,.138],[.184,.126,.092],[.21,.097,.06],[.119,.129,.125]])
            real=roof_photo(roofs)
            if real is not None:roof_col=real
            bounds.append([*footprint[:,:2].min(axis=0),*footprint[:,:2].max(axis=0),base_z,np.max(footprint[:,2])])
            for typ,rings in polys:
                data=tri_face(rings)
                if data is None:skips+=1;continue
                xyz,tri,n,uv=data
                wall=typ=='WallSurface'
                if wall:
                    uv[:,1]=xyz[:,2]-base_z;uv[:,0]-=uv[:,0].min();top=uv[uv[:,1]>1.,1]
                    size=np.array([uv[:,0].max(),top.min() if len(top) and uv[:,1].min()<.6 else 0.])
                    xyz[uv[:,1]<.04,2]-=.64
                clr=wall_col if wall else roof_col
                if not wall:size=np.zeros(2)
                rgb=np.r_[clr,(.6 if hall else 1.) if wall else(.15 if hall else 0.)]
                coords2.append(np.broadcast_to(size,(len(xyz),2)))
                positions.append(xyz);coords.append(uv)
                colors.append(np.broadcast_to(rgb,(len(xyz),4)))
                faces.append(tri+points)
                normals1.append(np.broadcast_to(n,(len(xyz),3)))
                points+=len(xyz)
        print(gml.name,count,points)
    def put(xyz,tri,n,uv,col,kind):
        nonlocal points
        positions.append(xyz);coords.append(uv);coords2.append(np.zeros((len(xyz),2)));colors.append(np.broadcast_to(np.r_[col,kind],(len(xyz),4)))
        faces.append(tri+points);normals1.append(np.broadcast_to(n,(len(xyz),3)));points+=len(xyz)
    castle(put)
    print("LoD2 shells",count,"degenerate faces",skips)
    np.save(CACHE/'building_bounds.npy',np.array(bounds))
    assert count>150
    xyz=np.vstack(positions)
    nn=np.vstack(normals1)
    uv=np.vstack(coords);uv2=np.vstack(coords2)
    indices=np.vstack(faces)
    color=np.vstack(colors)
    w=Writer('buildings')
    for ids,index in chunks(indices,xyz,256.):
        w.add(4,xyz[ids],index,nn[ids],uv=uv[ids],uv2=uv2[ids],colors=color[ids])
    w.finish()
if __name__=='__main__':create()

