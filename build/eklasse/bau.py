"""Builds the saloon in Blender.  blender -b --python build/eklasse/bau.py"""
import sys,os
H=os.path.dirname(os.path.abspath(__file__));sys.path[:0]=[H,os.path.dirname(H)]
from meshlib import *
import numpy as np,teile,kontur as ko,flaeche as fl
SHIFT=.17
def mats():
    material('Lack','0c0d10',.5,.2,coat=1.,norm='paint',ns=.136);material('Optik','dfe8ee',0,.05);material('LED','eef4ff',0,.3,glow=1.);material('Ruecklicht','ff2015',0,.3,glow=1.2);material('Bremslicht','ff1a10',0,.3,glow=.4)
    material('E Chrom','d9dcdf',1.,.11);material('E Schwarzglanz','07080a',0,.07,coat=.6);material('E Kunststoff','15171a',0,.62);material('E Dunkel','050607',0,.8);material('E Radhaus','040404',1.,1.)
    material('E Gitter','0a0b0d',.3,.32);material('E Gitterplatte','17191c',.35,.38);material('E Glas','20262b',0,.04);material('E Linse','dfe6ee',.35,.18,glow=.28);material('E Lampengrund','08090b',.7,.2)
    material('E Rubin','6e070c',0,.04);material('E Klarglas','8a3038',0,.03);material('E Reflektor','4c0d12',.8,.30);material('Lichthof','ff2a18',0,.5,glow=.5);material('E Rubingrund','48070b',.55,.30);material('E Diffusor','34373b',.25,.42)
    material('E Felge','c9ccd0',1.,.24);material('E Felge dunkel','2a2c30',.8,.4);material('E Gummi','0a0a0b',0,.94);material('E Flanke','0d0d0e',0,.86);material('Bremsscheibe','8d8f92',1.,.33)
    material('E Sattel','3a3d41',.5,.45);material('E Spiegel','aeb9c4',1.,.03);material('E Stern','e4e7ea',.75,.30);material('E Schrift','1a1b1d',0,.5);material('E Blinker','ff8a1e',0,.3);material('E Kennzeichen','e9eaec',0,.4);material('E Europa','0b3a94',0,.4);material('E Sterne','f4c81c',0,.4)
    import licht;licht.mats()
    for n in ('Optik','E Rubin','E Glas','E Klarglas','Lichthof'):
        m=materials[n];m.node_tree.nodes['Principled BSDF'].inputs['Alpha'].default_value={'Optik':.05,'E Rubin':.30,'E Klarglas':.22,'Lichthof':.25}.get(n,.45);m.surface_render_method='BLENDED'
def emit(node,mat,V,N,F,mirror=False):
    """One mesh with its own normals."""
    V=np.array(V);N=np.array(N);F=np.array(F)
    if mirror:V=V*[-1,1,1];N=N*[-1,1,1];F=F[:,::-1]
    V=V+[0,SHIFT,0];a=V[F];ok=np.linalg.norm(np.cross(a[:,1]-a[:,0],a[:,2]-a[:,0]),axis=1)>1e-11;F=F[ok]
    group(node);me=bpy.data.meshes.new(node);me.from_pydata(V.tolist(),[],F.tolist());me.update();me.shade_smooth();me.normals_split_custom_set_from_vertices(N.tolist())
    o=bpy.data.objects.new(node,me);scn.collection.objects.link(o);attach(o,mat);return o
def decimate(V,F,ratio):
    me=bpy.data.meshes.new('t');me.from_pydata(V.tolist(),[],F.tolist());me.update();o=bpy.data.objects.new('t',me);scn.collection.objects.link(o)
    m=o.modifiers.new('d','DECIMATE');m.ratio=ratio;m.use_collapse_triangulate=True;d=bpy.context.evaluated_depsgraph_get();q=o.evaluated_get(d).to_mesh()
    v=np.empty(len(q.vertices)*3);q.vertices.foreach_get('co',v);f=np.empty(len(q.loops),int);q.loops.foreach_get('vertex_index',f)
    bpy.data.objects.remove(o,do_unlink=True);bpy.data.meshes.remove(me);return v.reshape(-1,3),f.reshape(-1,3)
def both(node,mat,p):
    if node.endswith('_'):emit(node[:-1]+'L',mat,p.V,p.N,p.F);emit(node[:-1]+'R',mat,p.V,p.N,p.F,True)
    else:emit(node,mat,p.V,p.N,p.F);emit(node,mat,p.V,p.N,p.F,True)
def emit_raw(node,mat,V,N,F):
    """Both halves without the shift of the body origin, for the interior."""
    for mirror in (False,True):o=emit(node,mat,V,N,F,mirror);o.location.y=-SHIFT
def cockpit(skin,lite=False):
    """The interior as its own file, seen from the driver's seat."""
    import innen;sk=teile.Skins(skin);innen.build(sk,lite);shapes=None
    if not lite:shapes=innen.wiper();innen.rain_pane(sk)
    for g in groups:
        for o in groups[g]:o.location.y+=SHIFT
    if lite:
        # the game adds the steering wheel of the cockpit file, it has to turn
        for o in groups.pop('Lenkrad'):bpy.data.objects.remove(o,do_unlink=True)
        groups['Innenraum']=[o for g in list(groups) for o in groups.pop(g)];o=merge('Innenraum')
        shrink(o,40000);return
    import anbau;from damage import install
    for sx,e in ((-1,''),(1,'R')):anbau.mirror(sx,'Spiegelrahmen'+e,'Spiegelflaeche'+e)
    w=innen.WHEEL+Vector((0,SHIFT,0))
    for g in list(groups):merge(g,origin=w if g=='Lenkrad' else (0,0,0))
    for g in ('Cockpit','Lenkrad'):
        # the grain of leather and fabric is finer than that of the body textures
        d=groups[g][0].data.uv_layers[0].data;a=np.empty(len(d)*2,'f');d.foreach_get('uv',a);d.foreach_set('uv',a*4.5)
    innen.straighten(groups['Lenkrad'][0]);prepare_morphs()
    o=groups['Einarmwischer'][0];o.shape_key_add(name='Basis',from_mix=False)
    for k,v in enumerate(shapes[1:],1):
        q=o.shape_key_add(name='Hub_%d'%k,from_mix=False);q.data.foreach_set('co',(v+[0,SHIFT,0]).astype('f').ravel());q.value=0
    for e,i in (('',18),('R',19)):
        for n in ('Spiegelrahmen','Spiegelflaeche'):install(groups[n+e][0],[i],5)
def shrink(o,want):
    n=sum(len(p.vertices)-2 for p in o.data.polygons)
    if n<=want:return
    bpy.ops.object.select_all(action='DESELECT');o.select_set(True);bpy.context.view_layer.objects.active=o
    d=o.modifiers.new('Fernansicht','DECIMATE');d.ratio=want/n;d.use_collapse_triangulate=True;bpy.ops.object.modifier_apply(modifier=d.name);print('SHRINK',o.name,n,len(o.data.polygons))
def channels(n):
    """Damage channels a part of the body can take part in."""
    if n.startswith('Rad') and len(n)==5:return [22+('VL','VR','HL','HR').index(n[3:])]
    if n in ('Scheibe','Scheibenrahmen','Wischer','Wasserkasten'):return [14,15]
    if n=='Heckglas':return [21]
    if n.startswith('Fenster'):return [16 if n[-1]=='L' else 17]
    if n.startswith('Spiegel'):return [18,2] if n[-1]=='L' else [19,3]
    if n.startswith('Sattel') or n in ('Innenraum','Dach','Boden'):return []
    front=[0,1,6,8,10,11];rear=[4,5,7,9,12,13];mid=[2,3,26,27]
    if n in ('Haube','Haubenrand','SchuerzeV','Splitter'):z=front
    elif n in ('Heckklappe','SchuerzeH','Diffusor','Blende'):z=rear
    elif n=='Karosserie':z=mid+[10,11]+rear
    elif n.startswith(('FlankeV','RadhausV')):z=front+mid
    elif n.startswith(('FlankeH','RadhausH')):z=rear+mid
    elif n.startswith('LichtV'):z=front+[28,29]
    elif n.startswith('LichtH'):z=rear+[30,31]
    else:z=mid+[10,11,12,13]
    if n[-1] in 'LR' and n!='Karosserie':z=[i for i in z if i in (6,7,8,9) or i%2==(n[-1]=='R')]
    return z
def far():
    """One skin and four wheels for cars in the distance."""
    material('Fernverglasung','15252e',.475,.174,0.,.836);material('Eloxal','101214',.3,.5);wheels=[]
    for n in list(groups):
        o=groups.pop(n)[0]
        if n.startswith('Sattel') or n in ('Innenraum','Wischer','Boden'):bpy.data.objects.remove(o,do_unlink=True);continue
        if o.data.shape_keys:o.shape_key_clear()
        for i,m in enumerate(o.data.materials):
            k=m.name;k='Fernverglasung' if k=='E Glas' else 'Ruecklicht' if k in ('E Rubin','E L Rand','E Rubingrund','Lichthof') else 'E Chrom' if k in ('E Reflektor','E Klarglas') else k if k in ('Lack','LED','Bremslicht','Ruecklicht','E Chrom','E Felge','E Gummi') else 'Eloxal'
            if m.name in ('Optik',):k='E Chrom'
            o.data.materials[i]=materials[k]
        if n.startswith('Rad') and len(n)==5:wheels.append(o)
        else:groups.setdefault('Haut',[]).append(o)
    for o in [merge('Haut')]+wheels:
        me=o.data;old=[m.name for m in me.materials];new=list(dict.fromkeys(old));ids=np.array([new.index(old[p.material_index]) for p in me.polygons],np.int32);me.materials.clear()
        for m in new:me.materials.append(materials[m])
        me.polygons.foreach_set('material_index',ids);shrink(o,24000 if o.name=='Haut' else 1900)
    from damage import install
    prepare_morphs();install(bpy.data.objects['Haut'],range(6),5);export('eklasse_lod')
if __name__=='__main__' and 'innen' in sys.argv:
    mats();skin=sys.argv[-1];teile.THIN=decimate;cockpit(skin)
    if 'export' in sys.argv:export('eklasse_cockpit')
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(os.path.dirname(skin),'innen.blend'))
elif __name__=='__main__':
    mats();skin=sys.argv[-1];teile.THIN=decimate
    if 'export' in sys.argv:cockpit(skin,True)
    for node,mat,p in teile.build(skin):both(node,mat,p)
    import anbau,rad
    anbau.build();rad.build()
    for g in list(groups):
        if g!='Innenraum':merge(g,origin=rad.ORIGIN.get(g,(0,0,0)))
    if 'export' in sys.argv:
        from damage import install
        prepare_morphs()
        for g in groups:
            if channels(g):install(groups[g][0],channels(g),5)
        export('eklasse')
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(os.path.dirname(skin),'roh.blend'))
    if 'export' in sys.argv:far()
