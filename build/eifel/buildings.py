"""Triangulate the official LVermGeoRP LoD2 building shells.
Retain wall and roof planes in UTM, including courtyard openings.
"""
from streams import *
from lxml import etree as ET
import shapely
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

def create():
    count=0;skips=0
    positions=[];normals1=[];coords=[];faces=[];colors=[];points=0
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
            count+=1
            base_z=np.min(footprint[:,2])
            wall_col=rng.choice([[.68,.632,.568],[.47,.375,.264],[.56,.553,.546],[.641,.614,.563],[.375,.306,.292],[.704,.625,.503]])
            roof_col=rng.choice([[.082,.094,.1],[.12,.135,.138],[.184,.126,.092],[.21,.097,.06],[.119,.129,.125]])
            bounds.append([*footprint[:,:2].min(axis=0),*footprint[:,:2].max(axis=0),base_z,np.max(footprint[:,2])])
            for typ,rings in polys:
                data=tri_face(rings)
                if data is None:skips+=1;continue
                xyz,tri,n,uv=data
                wall=typ=='WallSurface'
                if wall:
                    uv[:,1]=xyz[:,2]-base_z
                    xyz[uv[:,1]<.04,2]-=.64
                clr=wall_col if wall else roof_col
                rgb=np.r_[clr,float(wall)]
                positions.append(xyz);coords.append(uv)
                colors.append(np.broadcast_to(rgb,(len(xyz),4)))
                faces.append(tri+points)
                normals1.append(np.broadcast_to(n,(len(xyz),3)))
                points+=len(xyz)
        print(gml.name,count,points)
    print("LoD2 shells",count,"degenerate faces",skips)
    np.save(CACHE/'building_bounds.npy',np.array(bounds))
    assert count>150
    xyz=np.vstack(positions)
    nn=np.vstack(normals1)
    uv=np.vstack(coords)
    indices=np.vstack(faces)
    color=np.vstack(colors)
    w=Writer('buildings')
    for ids,index in chunks(indices,xyz,256.):
        w.add(4,xyz[ids],index,nn[ids],uv=uv[ids],colors=color[ids])
    w.finish()
if __name__=='__main__':create()

