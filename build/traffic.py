"""Low-cost opponent meshes. The 1:1 source and the export for the player stay intact."""
from coachwork import *
from damage import install

def traffic():
    # Keep wheel pivots separate. Merge static parts and share distant material slots.
    omit=('Sattel','Emblem','Wischer','Radhaus','Traeger')
    far=material('Fernverglasung','192b34',.487,.133,coat=.863)
    palette={'Lack':P,'LED':LED,'Ruecklicht':RED,'Bremslicht':BRAKE,'Glas':far,'Optik':GL,
        'Alu':W,'Projektor':GL,'Weiss':W,'Felge':D,'Carbon':B,'Linse':GL,'Spiegelchrom':D,
        'Bremsscheibe':M,'Bremse':CAL,'Gummi':T,'Vertiefung':K,'Pianolack':GL,'Rubin':MR}
    candidates=[]
    rolling=[]
    for o in list(scn.objects):
        if o.name.startswith(omit) or o.name in ('Innenraum','Fahrer','Karosserie','Boden','InnenhautL','InnenhautR'):
            bpy.data.objects.remove(o,do_unlink=True)
            continue
        if o.data.shape_keys:o.shape_key_clear()
        if o.name in ['RadVL','RadVR','RadHL','RadHR']:rolling.append(o)
        else:candidates.append(o)
    bpy.ops.object.select_all(action='DESELECT')
    for o in candidates:o.select_set(True)
    bpy.context.view_layer.objects.active=candidates[0]
    bpy.ops.object.join()
    base=candidates[0];base.name='Haut';base.data.name='Fernsicht'
    for obj in [base]+rolling:
        me=obj.data
        old=[m.name for m in me.materials]
        new=[palette.get(m,B) for m in old]
        if obj!=base:new=[m if m in [T,W,D] else B for m in new]
        ids=list(dict.fromkeys(new))
        indices=[ids.index(new[p.material_index]) for p in me.polygons]
        me.materials.clear()
        for m in ids:me.materials.append(materials[m])
        for p,index in zip(me.polygons,indices):p.material_index=index
        bpy.ops.object.select_all(action='DESELECT')
        obj.select_set(True)
        bpy.context.view_layer.objects.active=obj
        mod=obj.modifiers.new('Fernansicht','DECIMATE')
        mod.decimate_type='COLLAPSE'
        mod.ratio=.246 if obj==base else .166
        mod.use_collapse_triangulate=True
        bpy.ops.object.modifier_apply(modifier=mod.name)
        obj.data.validate(clean_customdata=False)
        obj.data.update()
        assert not obj.data.validate(clean_customdata=False),obj.name
        print('DISTANCE',obj.name,len(obj.data.polygons))
    prepare_morphs()
    install(base,(0,1,2,3,4,5),INDEX)
    export(ID+'_lod')
