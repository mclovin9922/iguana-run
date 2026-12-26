import numpy as np
from PIL import Image
from numpy.fft import fft2,ifft2,fftfreq
R=np.random.default_rng(4);O='/home/user/iguana-run/assets/env/'
def tn(n,beta,lo=1,hi=1e9):
    f=np.hypot(*np.meshgrid(fftfreq(n)*n,fftfreq(n)*n));a=np.where((f>=lo)&(f<=hi),1/np.maximum(f,1)**beta,0)
    x=np.real(ifft2(fft2(R.normal(size=(n,n)))*a));x-=x.mean();return x/x.std()
def nm(h,k):
    dx=(np.roll(h,-1,1)-np.roll(h,1,1))*k;dy=(np.roll(h,-1,0)-np.roll(h,1,0))*k;l=np.sqrt(dx*dx+dy*dy+1);return np.dstack([-dx/l,dy/l,1/l])*.5+.5
def sv(a,p,q=90):Image.fromarray((np.clip(a,0,1)*255).astype(np.uint8)).save(O+p,quality=q)
def vor(n,c,k=2):
    p=R.random((c,2))*n;y,x=np.mgrid[0:n,0:n];b=np.full((k,n,n),1e9)
    for q in p:
        dx=np.abs(x-q[0]);dy=np.abs(y-q[1]);d=np.hypot(np.minimum(dx,n-dx),np.minimum(dy,n-dy))
        m=np.maximum(b[0],d);b[0]=np.minimum(b[0],d);b[1]=np.minimum(b[1],m)
    return b
n=512
sv(nm(tn(n,1.6,3,60),2.2),'water_n.jpg',92)
# foam: r lacy cells, g fine bubbles, b large noise
b=vor(n,170);w=np.hypot(tn(n,2,1,20)*0,0)
lace=np.exp(-(b[1]-b[0])/5.5);b2=vor(n,1400);fine=np.exp(-(b2[1]-b2[0])/2.2)
big=1/(1+np.exp(-tn(n,1.8,1,24)*1.6))
sv(np.dstack([lace,np.clip(fine*.8+lace*.3,0,1),big]),'foam.jpg')
# caustics
a=vor(n,60);c=vor(n,75);k=np.minimum(np.exp(-(a[1]-a[0])/7),np.exp(-(c[1]-c[0])/9)+.25)
sv(k**1.3,'caustic.jpg')
# soft puff particle atlas: puff | droplet spray | feather-ish | streak
s=256;y,x=np.mgrid[0:s,0:s]/s*2-1;r=np.hypot(x,y);T=np.zeros((s,s*4))
nz=tn(s,1.5,2,40);T[:,:s]=np.clip((1-r)*1.6+nz*.22*(1-r),0,1)**1.5*(r<1)
d=np.zeros((s,s))
for _ in range(240):
    a=R.random()*6.28;q=R.random()**.6*.85;rad=.008+.035*R.random()**3;d=np.maximum(d,np.clip((rad-np.hypot(x-np.cos(a)*q,y-np.sin(a)*q))/.012+.3,0,1)*(1-q*.6))
T[:,s:2*s]=d
T[:,2*s:3*s]=np.clip(1-np.abs(y-.25*x*x)/(.24*np.sqrt(np.clip(1-x*x,0,1))+1e-3),0,1)**.5*(np.abs(x)<1)
T[:,3*s:]=np.exp(-(y/.12)**2)*np.clip(1-x*x,0,1)
Image.fromarray(np.dstack([np.full((s,s*4,3),255),(np.clip(T,0,1)*255)]).astype(np.uint8)).save(O+'puffs.png')
