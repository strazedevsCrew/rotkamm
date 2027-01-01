"""Generate service-only wheel and rotor meshes from the exported Blender cars.
Materials are reused from the active car, including its livery and normal maps.
No wheel splitting or readback on the render thread.
"""
import json
from pathlib import Path
import struct
import numpy as np

assets = Path(__file__).resolve().parents[1] / "game/assets/models"
doc = dict(asset=dict(version="2.0", generator="Rotkamm Boxenservice"), scene=0,
           scenes=[dict(nodes=[])], nodes=[], meshes=[], materials=[], accessors=[],
           bufferViews=[], buffers=[])
binary = bytearray()
palette = {}

def accessor(data, kind, is_index=False):
    while len(binary) % 4:
        binary.append(0)
    view = dict(buffer=0, byteOffset=len(binary), byteLength=data.nbytes,
                target=34963 if is_index else 34962)
    acc = dict(bufferView=len(doc["bufferViews"]), componentType=5123 if is_index else 5126,
               type=kind, count=len(data))
    if kind == "VEC3":
        acc.update(min=data.min(axis=0).tolist(), max=data.max(axis=0).tolist())
    doc["accessors"].append(acc)
    doc["bufferViews"].append(view)
    binary.extend(data.tobytes())
    return len(doc["accessors"])-1

def submesh(prims, arrays, tris, material):
    if not len(tris):
        return
    used, remap = np.unique(tris.reshape(-1), return_inverse=True)
    assert len(used) < 65535
    attrs = {key:accessor(arr[used], "VEC%d" % arr.shape[1]) for key,arr in arrays.items()}
    if material not in palette:
        palette[material]=len(doc["materials"])
        doc["materials"].append(dict(name=material))
    prims.append(dict(attributes=attrs, material=palette[material],
                      indices=accessor(remap.reshape(-1).astype("<u2"), "SCALAR", True)))

def car(index, model):
    raw=(assets / (model + ".glb")).read_bytes()
    size=struct.unpack_from("<I",raw,12)[0]
    source=json.loads(raw[20:20+size])
    buf=raw[28+size:]
    def read(key):
        a=source["accessors"][key]
        b=source["bufferViews"][a["bufferView"]]
        assert "byteStride" not in b
        start=b.get("byteOffset",0)+a.get("byteOffset",0)
        kind={5123:"<u2",5125:"<u4",5126:"<f4"}[a["componentType"]]
        n=a["count"]
        dim={"SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4}[a["type"]]
        return np.frombuffer(buf,dtype=kind,count=n*dim,offset=start).reshape(n,dim)
    for j,key in enumerate(["VL","VR","HL","HR"]):
        node=next(o for o in source["nodes"] if o["name"]=="Rad"+key)
        assert not any(k in node for k in ("rotation","scale","matrix"))
        wheel, rotor=[], []
        count=np.zeros(2,dtype=int)
        for p in source["meshes"][node["mesh"]]["primitives"]:
            data={k:read(a) for k,a in p["attributes"].items() if k in ("POSITION","NORMAL","TANGENT","TEXCOORD_0")}
            name=source["materials"][p["material"]]["name"]
            tri=read(p["indices"]).reshape(-1,3)
            pts=data["POSITION"][tri]
            depth=np.abs(pts[:,:,0]).max(axis=1)
            radii=np.linalg.norm(pts[:,:,1:],axis=-1)
            if model=="lcgt3":
                keep=np.full(len(tri),name=="brake_disc_iron",bool)
                if name=="plain_colours":
                    keep=(depth<.097) & (radii.max(axis=1)<.191)
            elif model=="vanta":
                # Vanta has deeper rear wheels. Identify the carbon-ceramic
                # rotor, its fasteners and bell within the caliper plane.
                keep=(depth<(.099 if j<2 else .114)) & (radii.max(axis=1)<.215)
            elif model=="eklasse":
                # Drilled steel disc with its bell, behind the spokes.
                keep=np.full(len(tri),name=="Bremsscheibe",bool)
                if name=="E Dunkel":keep=(depth<.02) & (radii.max(axis=1)<.19)
                if name=="E Felge dunkel":keep=(depth<.0345) & (radii.min(axis=1)>.06) & (radii.max(axis=1)<.10)
            else:
                keep=np.full(len(tri),name in ("Bremsscheibe","Vertiefung"),bool)
                if name=="Alu":keep=(depth<.051) & (radii.min(axis=1)>.179)
                if name=="Titan":keep=(depth<.073) & (radii.min(axis=1)>.091) & (radii.max(axis=1)<.105)
            submesh(wheel,data,tri[~keep],name)
            submesh(rotor,data,tri[keep],name)
            count += (len(tri)-keep.sum(),keep.sum())
        assert count[0]>7400 and count[1]>1100, (key,count)
        for name,prims in (("Rad",wheel),("Rotor",rotor)):
            nm="%s%d%s"%(name,index,key)
            doc["scenes"][0]["nodes"].append(len(doc["nodes"]))
            doc["nodes"].append(dict(mesh=len(doc["meshes"]), name=nm))
            doc["meshes"].append(dict(name=nm,primitives=prims))
        print(model,key,"wheel / rotor triangles",*count)

for i,name in enumerate(("vela","orsa","kiro","vanta","lcgt3","eklasse")):
    car(i,name)
doc["asset"]["copyright"]="Wheel set 5 • LC-GT3 by LibreCorsa, https://librecorsa.org. © 2026 Alp Yalay, AGPL-3.0-or-later with additional terms. ROTKAMM separated the wheels from the brake discs for service."
doc["buffers"].append(dict(byteLength=len(binary)))
text=json.dumps(doc,separators=(",",":")).encode()
text+=b" "*(-len(text)%4)
binary.extend(b"\0"*(-len(binary)%4))
with (assets / "wechsel.glb").open("wb") as f:
    f.write(struct.pack("<4sIII4s",b"glTF",2,28+len(text)+len(binary),len(text),b"JSON"))
    f.write(text)
    f.write(struct.pack("<I4s",len(binary),b"BIN\0"))
    f.write(binary)

