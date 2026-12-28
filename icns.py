import struct,pathlib
def chunk(tag,data):
 return tag.encode()+struct.pack('>I',len(data)+8)+data
data=b''
for size,tag in [(32,'icp5'),(128,'ic07'),(256,'ic08'),(512,'ic09'),(1024,'ic10')]:
 name=f'icon_{size}x{size}' if size<1024 else 'icon_512x512@2x'
 data+=chunk(tag,pathlib.Path('build/Feny.iconset/'+name+'.png').read_bytes())
pathlib.Path('build/stage/Feny.app/Contents/Resources/Feny.icns').write_bytes(chunk('icns',data))
