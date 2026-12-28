# Takes the hard rim off the moon pasted into the graveyard's sky: moon_sky.py sky.hdr
import sys,numpy as np
b=open(sys.argv[1],'rb').read(); i=b.index(b'\n\n')+2; j=b.index(b'\n',i); d=b[i:j].split(); h,w=int(d[1]),int(d[3]); D=np.frombuffer(b[j+1:],np.uint8); o=np.zeros((h,w,4),np.uint8); p=0
if D[0]==2 and D[1]==2:
    for y in range(h):
        p+=4
        for c in range(4):
            x=0
            while x<w:
                n=int(D[p]);p+=1
                if n>128: o[y,x:x+n-128,c]=D[p];p+=1;x+=n-128
                else: o[y,x:x+n,c]=D[p:p+n];p+=n;x+=n
else: o=D[:h*w*4].reshape(h,w,4).copy()
r=o[...,:3]*np.exp2(o[...,3:].astype(float)-136)
cx,cy,R=615,216.5,80; Y,X=np.mgrid[0:h,0:w]; q=np.hypot(X-cx,Y-cy); was=r.copy()
for y in range(int(cy-R),int(cy+R)+1):
    half=int(np.sqrt(max(0,R*R-(y-cy)**2))); a,c=cx-half-1,cx+half+1; L=was[y,a-4:a].mean(0); M=was[y,c:c+4].mean(0)
    t=np.linspace(0,1,c-a)[:,None]; r[y,a:c]=L*(1-t)+M*t
from math import pi
ring=was[(q>34)&(q<40)].mean(0); extra=np.clip(was-ring,0,None)*np.clip((34-q)/14,0,1)[...,None]; r+=extra
# below the horizon the moon's old reflection goes too
m=np.maximum(r.max(2),1e-32); f,e=np.frexp(m); s=f*256/m; out=np.dstack([np.clip(r*s[...,None],0,255),np.clip(e+128,0,255)]).astype(np.uint8)
with open(sys.argv[1],'wb') as g:
    g.write(b'#?RADIANCE\nFORMAT=32-bit_rle_rgbe\n\n-Y %d +X %d\n'%(h,w))
    for y in range(h):
        g.write(bytes([2,2,w>>8,w&255]))
        for c in range(4):
            for x in range(0,w,128): k=out[y,x:x+128,c]; g.write(bytes([len(k)])+k.tobytes())
