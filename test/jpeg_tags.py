def fix_order(data):
    # Some packed sRGB JPEGs begin their sole APP2 chunk at zero. libjpeg-turbo
    # requires ICC chunk numbering to start at one. Only the segment number
    # changes, preserving the profile payload and every compressed scan byte.
    old=b'\xff\xe2\x01\xf0ICC_PROFILE\0\0\1'
    new=b'\xff\xe2\x01\xf0ICC_PROFILE\0\1\1'
    return data.replace(old,new)

from pathlib import Path
for file in Path("work/game/assets/models").glob("lcgt3*.glb"):
    a=file.read_bytes()
    b=fix_order(a)
    print(file.name,a.count(b'ICC_PROFILE'),a!=b)
    if a!=b:file.write_bytes(b)
