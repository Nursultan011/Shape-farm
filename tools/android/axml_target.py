"""Ставит targetSdkVersion в двоичном AndroidManifest.xml (Godot 4.5 без gradle всегда пишет 35)."""
import struct,sys
src,dst,target=sys.argv[1],sys.argv[2],int(sys.argv[3])
b=bytearray(open(src,'rb').read()); pos=8; res=[]; n=0
while pos<len(b):
    t,h,size=struct.unpack_from('<HHI',b,pos)
    if t==0x0180: res=list(struct.unpack_from('<%dI'%((size-h)//4),b,pos+h))
    elif t==0x0102:
        ext=pos+h; start,asize,cnt=struct.unpack_from('<HHH',b,ext+8)
        for i in range(cnt):
            a=ext+start+i*asize; name=struct.unpack_from('<I',b,a+4)[0]
            if name<len(res) and res[name]==0x01010270: struct.pack_into('<I',b,a+16,target); n+=1
    pos+=size
assert n==1,f'targetSdkVersion найден {n} раз'
open(dst,'wb').write(b)
