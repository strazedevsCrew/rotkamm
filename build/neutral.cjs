// Blender stores absolute paths. Replace the Windows user name in saved scenes
// with a neutral word of the same length, so no offset in the file changes.
// Usage: node build/neutral.cjs blender/Szenen/*.blend
const zlib=require("zlib"),fs=require("fs"),os=require("os"),{Transform}=require("stream"),{pipeline}=require("stream/promises");
const user=os.userInfo().username,word="ROTKAMM_ROTKAMM_ROTKAMM".slice(0,user.length);
if(word.length!==user.length)throw Error("user name too long");
const pairs=["\\","/"].map(s=>[Buffer.from("Users"+s+user),Buffer.from("Users"+s+word)]);
const keep=pairs[0][0].length-1;
(async()=>{for(const file of process.argv.slice(2)){
  let tail=Buffer.alloc(0),count=0;
  const swap=b=>{for(const[a,c]of pairs)for(let i=b.indexOf(a);i>=0;i=b.indexOf(a,i)){c.copy(b,i);count++}return b};
  const t=new Transform({transform(d,_,cb){const b=swap(Buffer.concat([tail,d]));const n=Math.max(0,b.length-keep);tail=Buffer.from(b.subarray(n));cb(null,b.subarray(0,n))},flush(cb){cb(null,tail)}});
  const head=Buffer.alloc(4),fd=fs.openSync(file,"r");fs.readSync(fd,head,0,4,0);fs.closeSync(fd);
  const packed=head.readUInt32LE(0)===0xFD2FB528;
  await pipeline(...[fs.createReadStream(file),packed&&zlib.createZstdDecompress(),t,packed&&zlib.createZstdCompress(),fs.createWriteStream(file+".neu")].filter(Boolean));
  if(count)fs.renameSync(file+".neu",file);else fs.unlinkSync(file+".neu");
  console.log(file,count,"paths");
}})();
