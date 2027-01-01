// LC-GT3 by LibreCorsa — https://librecorsa.org
// Decode the supplied web GLB losslessly for Blender. No network or npm needed.
// The original file, its author information and its coordinate system stay intact.
const fs = require('node:fs');
const path = require('node:path');
const meshopt = require('./meshopt_decoder.cjs');
const assert = require('node:assert/strict');
const src = fs.readFileSync(path.join(__dirname,'lc-gt3-web.glb'));
const filename = path.resolve(__dirname, '../../blender/lc-gt3-expanded.glb');
assert.equal(src.toString('ascii', 0,4),'glTF');
assert.equal(src.readUInt32LE(8),src.length);
const end = 20 + src.readUInt32LE(12);
const doc = JSON.parse(src.toString('utf8',20,end));
const bin = src.subarray(end+8);
const ext='EXT_meshopt_compression';
async function convert() {
    await meshopt.ready;
    assert.equal(doc.buffers.length,2);
    const raw = Buffer.alloc(doc.buffers[1].byteLength);
    const first = Math.min(...doc.bufferViews.filter(v=>v.extensions?.[ext]).map(v=>v.extensions[ext].byteOffset));
    assert.equal(first%4,0);
    for(const v of doc.bufferViews){
        const e = v.extensions?.[ext];
        if(!e){
            assert.equal(v.buffer,0);
            assert.ok(v.byteOffset+v.byteLength<=first);
            continue;
        }
        assert.equal(e.buffer,0);
        assert.equal(v.buffer,1);
        assert.equal(v.byteLength,e.byteStride*e.count);
        const dst=raw.subarray(v.byteOffset,v.byteOffset+v.byteLength);
        meshopt.decodeGltfBuffer(dst,e.count,e.byteStride,bin.subarray(e.byteOffset,e.byteOffset+e.byteLength),e.mode,e.filter);
        v.buffer=0;
        v.byteOffset+=first;
        delete v.extensions[ext];
        if(!Object.keys(v.extensions).length) delete v.extensions;
    }
    const decoded=Buffer.concat([bin.subarray(0,first),raw]);
    doc.buffers=[{byteLength:decoded.length}];
    for(const k of ['extensionsRequired','extensionsUsed'])doc[k]=doc[k].filter(x=>x!==ext);
    doc.asset.generator='ROTKAMM | Meshoptimizer 1.3.0 • lossless buffer decompression';
    const json=Buffer.from(JSON.stringify(doc));
    const padded=Buffer.concat([json, Buffer.alloc((4-json.length%4)%4,0x20)]);
    const length=28+padded.length+decoded.length;
    const hdr=Buffer.alloc(20);
    const body=Buffer.alloc(8);
    [0x46546c67,2,length,padded.length,0x4e4f534a].forEach((v,i)=>hdr.writeUInt32LE(v,4*i));
    body.writeUInt32LE(decoded.length,0);body.writeUInt32LE(0x004e4942,4);
    fs.mkdirSync(path.dirname(filename),{recursive:true});
    fs.writeFileSync(filename,Buffer.concat([hdr,padded,body,decoded]));
    console.log(doc.asset.copyright);
    console.log('Decompressed',doc.nodes.length,'nodes,',doc.meshes.length,'meshes,',length,'bytes');
}
convert().catch(e=>{console.error(e);process.exitCode=1;});
