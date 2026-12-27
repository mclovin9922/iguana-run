# calm_sky.py <in.hdr> <out.hdr> <ceiling>: rolls a sky's brightest parts off, so the sun does not
# burn out half the picture on phones. Halves its size. Needs hdr.load from sky.py's helpers.
import sys,numpy as np
def load(p):
    f=open(p,'rb')
    while f.readline().strip():pass
    a=f.readline().split();h,w=int(a[1]),int(a[3]);d=np.frombuffer(f.read(),np.uint8);o=np.zeros((h,w,4),np.uint8);i=0
    for y in range(h):
        i+=4
        for c in range(4):
            x=0
            while x<w:
                n=int(d[i]);i+=1
                if n>128:o[y,x:x+n-128,c]=d[i];i+=1;x+=n-128
                else:o[y,x:x+n,c]=d[i:i+n];i+=n;x+=n
    return o[...,:3]*np.exp2(o[...,3:].astype(np.float32)-136)
a=load(sys.argv[1]);h,w=a.shape[:2];a=a.reshape(h//2,2,w//2,2,3).mean((1,3));top=float(sys.argv[3]);l=a.max(2,keepdims=True);k=top*.35
m=np.where(l>k,k+(top-k)*(1-np.exp(-(l-k)/(top-k))),l);a=a*m/np.maximum(l,1e-6);print('mean',a[:h//4].mean(),'max',a.max())
l=np.maximum(a.max(2),1e-9);e=np.ceil(np.log2(l)).astype(int);b=np.zeros(a.shape[:2]+(4,),np.uint8);b[...,:3]=np.clip(a/np.exp2(e)[...,None]*256,0,255);b[...,3]=e+128
H,W=b.shape[:2];f=open(sys.argv[2],'wb');f.write(b'#?RADIANCE\nFORMAT=32-bit_rle_rgbe\n\n-Y %d +X %d\n'%(H,W))
for r in b:
    f.write(bytes([2,2,W>>8,W&255]))
    for c in range(4):
        v=r[:,c].tobytes()
        for i in range(0,W,128): s=v[i:i+128]; f.write(bytes([len(s)])+s)
