# Turns the bright holiday sky into a hazy, bruised one: sky.py <in.hdr> <out.hdr>
import sys,re,numpy as np
from scipy import ndimage as nd
b=open(sys.argv[1],'rb').read();m=re.search(rb'-Y (\d+) \+X (\d+)\n',b);H,W=int(m[1]),int(m[2]);p=m.end();o=np.zeros((H,W,4),'u1')
d=np.frombuffer(b,'u1')
for y in range(H):
    if W<8 or W>32767 or d[p]!=2 or d[p+1]!=2:o[y]=d[p:p+W*4].reshape(W,4);p+=W*4;continue
    p+=4
    for c in range(4):
        x=0
        while x<W:
            n=int(d[p]);p+=1
            if n>128:o[y,x:x+n-128,c]=d[p];p+=1;x+=n-128
            else:o[y,x:x+n,c]=d[p:p+n];p+=n;x+=n
e=o[...,3:].astype(int);c=o[...,:3]*np.where(e>0,2.0**(e-136),0)
L=(c@[.25,.65,.10])[...,None];v=np.linspace(0,1,H)[:,None,None]
s=L+(c-L)*.30;soft=np.minimum(L,4.0)
cl=np.clip((c[...,:1]/(c[...,2:]+1e-6)-.55)/.5,0,1)                     # 1 in cloud, 0 in clear blue
s=s*(.52+.40*cl)*np.array([1.05,.99,.93])
hz=np.exp(-((v-.5)/.085)**2);s=s*(1-hz*.75)+np.array([.62,.53,.43])*hz*.75*(.75+.25*np.clip(soft,0,1.5))
sun=np.clip((L-6)/20,0,1);s=s*(1-sun)+c*sun
mx=s.max(2);ex=np.where(mx>1e-9,np.ceil(np.log2(np.maximum(mx,1e-9))+1e-6),-128).astype(int);q=np.dstack([np.clip(s/np.exp2(ex)[...,None]*256,0,255),ex+128]).astype('u1')
open(sys.argv[2],'wb').write(b'#?RADIANCE\nFORMAT=32-bit_rle_rgbe\n\n-Y %d +X %d\n'%(H,W)+q.tobytes());print(W,H,c.mean((0,1)),s.mean((0,1)))
