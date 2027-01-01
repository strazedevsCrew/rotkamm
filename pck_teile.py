"""Read the directory of the game package embedded in a Godot 4 executable."""
import struct
def parts(data):
    """(start of the package, [(path,start,size,md5)]) with absolute positions."""
    assert data[-4:]==b'GDPC','no embedded package'
    length=struct.unpack('<Q',data[-12:-4])[0];base=len(data)-12-length
    assert data[base:base+4]==b'GDPC'
    version,_,_,_,flags,files=struct.unpack('<IIIIIQ',data[base+4:base+32])
    at=base+32
    if version>=3:
        at=base+struct.unpack('<Q',data[at:at+8])[0]
    else:at+=64
    first=base+files if flags&2 else files
    count=struct.unpack('<I',data[at:at+4])[0];at+=4;r=[]
    for _ in range(count):
        n=struct.unpack('<I',data[at:at+4])[0];path=bytes(data[at+4:at+4+n]).rstrip(b'\0').decode();at+=4+n
        offset,size=struct.unpack('<QQ',data[at:at+16]);md5=bytes(data[at+16:at+32]);at+=36
        r.append((path,first+offset,size,md5))
    return base,r
