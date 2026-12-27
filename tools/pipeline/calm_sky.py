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
a=load(sys.argv[1]);h,w=a.shape[:2];y0,x0=np.unravel_index(a.sum(2).argmax(),(h,w));a=a.reshape(h//2,2,w//2,2,3).mean((1,3));top=float(sys.argv[3]);l=a.max(2,keepdims=True);k=top*.35
m=np.where(l>k,k+(top-k)*(1-np.exp(-(l-k)/(top-k))),l);a=a*m/np.maximum(l,1e-6);print('mean',a[:h//4].mean(),'max',a.max())
if len(sys.argv)>4:                      # a full moon where the light comes from, this many degrees across
    H,W=a.shape[:2];y,x=np.mgrid[:H,:W];cy,cx=y0/2,x0/2;lat=(.5-cy/H)*np.pi;d=np.hypot((x-cx)*np.cos(lat),y-cy)*360/W;R=float(sys.argv[4])/2
    rg=np.random.default_rng(3);s=sum(np.sin((x-cx)*rg.uniform(-.9,.9)+(y-cy)*rg.uniform(-.9,.9)+rg.uniform(0,6)) for _ in range(9))/3
    glow=np.exp(-np.maximum(d-R,0)/3.2)[...,None]*np.array([.42,.52,.62])*top;a=np.where(d[...,None]<26,a*np.array([.45,.62,.85])+(a*0)+glow*.55,a)
    m=np.clip((R-d)*W/360+.5,0,1)[...,None];a=a*(1-m)+m*np.array([1.0,.97,.88])*top*(.86+.13*np.clip(s,-1,1))[...,None]
l=np.maximum(a.max(2),1e-9);e=np.ceil(np.log2(l)).astype(int);b=np.zeros(a.shape[:2]+(4,),np.uint8);b[...,:3]=np.clip(a/np.exp2(e)[...,None]*256,0,255);b[...,3]=e+128
H,W=b.shape[:2];f=open(sys.argv[2],'wb');f.write(b'#?RADIANCE\nFORMAT=32-bit_rle_rgbe\n\n-Y %d +X %d\n'%(H,W))
for r in b:
    f.write(bytes([2,2,W>>8,W&255]))
    for c in range(4):
        v=r[:,c].tobytes()
        for i in range(0,W,128): s=v[i:i+128]; f.write(bytes([len(s)])+s)
