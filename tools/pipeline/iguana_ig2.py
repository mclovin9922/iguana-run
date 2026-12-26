# Step 2: full-resolution skin maps (radius + colour) for body and two limbs.
import numpy as np
from ig1 import *
Tx=np.asarray(__import__('scanload').load('ig/a0c8.glb')[4]).astype(float)
# even out the scan's texture padding: none needed, sample with barycentrics
def skin(c,t,up0,lim,NT,extra=None):
    tg,si,up=frames(c,t,up0);th=np.linspace(0,2*np.pi,NT,endpoint=False)
    d=(np.cos(th)[None,:,None]*up[:,None]+np.sin(th)[None,:,None]*si[:,None]).reshape(-1,3);o=np.repeat(c[:,None],NT,1).reshape(-1,3)
    r,tri=cast(o,d);hit=o+d*np.nan_to_num(r)[:,None];ok=tri>=0;col=np.zeros((len(o),3))
    a=P[T[tri[ok]]];bc=trimesh.triangles.points_to_barycentric(a,hit[ok]);uv=(U[T[tri[ok]]]*bc[...,None]).sum(1)
    col[ok]=np.stack([nd.map_coordinates(Tx[...,k],[uv[:,1]%1*1024-.5,uv[:,0]%1*1024-.5],order=1,mode='wrap') for k in range(3)],1)
    nrm=np.cross(a[:,1]-a[:,0],a[:,2]-a[:,0]);nrm/=np.linalg.norm(nrm,axis=1,keepdims=True)+1e-9;fac=np.zeros(len(o));fac[ok]=np.abs((nrm*d[ok]).sum(1))
    r=r.reshape(len(c),NT);col=col.reshape(len(c),NT,3)
    L=lim(t)[:,None]
    if callable(extra):L=np.minimum(np.broadcast_to(L,r.shape),extra(t,th))
    bad=~(r<L);return r,col,bad,fac.reshape(r.shape)
def recentre(c,t,up0,lim,n=6,amt=.8,sm=3,keep=0):
    N=len(c)
    for it in range(n):
        tg,si,up=frames(c,t,up0);th=np.linspace(0,2*np.pi,64,endpoint=False);d=np.cos(th)[None,:,None]*up[:,None]+np.sin(th)[None,:,None]*si[:,None]
        r,_=cast(np.repeat(c[:,None],64,1).reshape(-1,3),d.reshape(-1,3));r=r.reshape(N,64);bad=~(r<lim(t)[:,None]);rr=np.where(bad,np.nan,r);md=np.nanmedian(rr,1)
        rr=np.where(bad,md[:,None],r);off=(rr[:,:,None]**2*d).mean(1)/rr.mean(1)[:,None];off*=np.clip(1-bad.mean(1)*2,0,1)[:,None];off=nd.gaussian_filter1d(np.nan_to_num(off),sm,axis=0)
        c=nd.gaussian_filter1d(c+off*amt,sm*.7,axis=0,mode='nearest');s=np.r_[0,np.cumsum(np.linalg.norm(np.diff(c,axis=0),axis=1))];t=np.linspace(0,s[-1],N);c=np.stack([np.interp(t,s,c[:,k]) for k in range(3)],1)
    return c,t
def inpaint(a,bad,it=700):
    # harmonic fill, wrapping round the ring
    a=np.where(bad[...,None] if a.ndim==3 else bad,0,a).astype(float);w=(~bad).astype(float);W=w[...,None] if a.ndim==3 else w
    x=a*W;m=w.copy();s=24.
    f=None
    for s in (3,8,20,45):
        g=[s,s]+([0] if a.ndim==3 else []);n=nd.gaussian_filter(x*W,g,mode=['nearest','wrap']+(['nearest'] if a.ndim==3 else []));q=nd.gaussian_filter(m,s,mode=['nearest','wrap']);q=q[...,None] if a.ndim==3 else q
        e=n/(q+1e-6);k=np.clip(q*6,0,1);f=e if f is None else f*np.clip(k0,0,1)+e*(1-np.clip(k0,0,1));k0=np.maximum(k,0) if s==3 else np.maximum(k0,k)
    f=nd.gaussian_filter(f,[4,4]+([0] if a.ndim==3 else []),mode=['nearest','wrap']+(['nearest'] if a.ndim==3 else []))
    soft=nd.gaussian_filter(nd.binary_dilation(np.pad(bad,((0,0),(12,12)),mode='wrap'),iterations=5).astype(float),2.5)[:,12:-12];soft=np.maximum(soft,bad)
    soft=soft[...,None] if a.ndim==3 else soft;return a*(1-soft)+f*soft
lm=lambda pts:(lambda t:np.interp(t,*zip(*pts)))
if __name__=='__main__':
    out={}
    # body: traced line, recentred only on the head, neck and tail
    c0,t0=curve(SP,400);c,t=recentre(c0,t0,(0,0,1),lm(RM),5,.6)
    # keep the tracing over the belly, where the log hides half of each ring
    s0=np.stack([np.interp(np.linspace(0,1,400),np.linspace(0,1,400),c0[:,k]) for k in range(3)],1);x=c[:,0];w=np.clip((s0[:,0]-(-5))/12,0,1)*np.clip((72-s0[:,0])/12,0,1);w=w*(t0<200);c=c*(1-w[:,None])+s0*w[:,None];c=nd.gaussian_filter1d(c,4,axis=0,mode='nearest')
    s=np.r_[0,np.cumsum(np.linalg.norm(np.diff(c,axis=0),axis=1))]
    N=1700;t=np.linspace(0,262,N);c=np.stack([np.interp(t,s,c[:,k]) for k in range(3)],1);c=nd.gaussian_filter1d(c,14,axis=0,mode='nearest')
    side=lambda t,th:np.where(np.abs(np.abs((th+np.pi)%(2*np.pi)-np.pi)-1.75)[None]<.75,np.interp(t,[0,55,70,84,95,128,140,150,175,300],[99,99,14.5,14,16,16,13,13,99,99])[:,None],99)
    r,col,bad,fac=skin(c,t,(0,0,1),lm([(0,9),(12,14),(30,16),(48,17),(60,16),(80,17),(110,16),(140,15),(165,14),(200,11),(230,9),(262,7)]),1024,side)
    print('body bad',bad.mean());out['body']=(r,col,bad,c,t,fac)
    for nm,pts,lim,up in(('hind',[(10,4,17),(10.5,14,17),(11,23,16.5),(8,29.5,16),(0,24,14.5),(-9,19.5,12),(-18,17,9.5),(-21,20,8)],[(0,10),(24,10),(34,8),(50,6.5),(70,5)],(0,0,1)),('fore',[(98,0,26),(91,4,22),(84,7.5,18),(81.5,10,14),(83.5,14,9),(86.5,19,5),(90,24,3)],[(0,8),(15,6.5),(25,5.5),(40,5)],(1,0,.3))):
        c,t=curve(pts,120);c,t=recentre(c,t,up,lm(lim),5,.5,4);s=t;t=np.linspace(0,s[-1],700);c=np.stack([np.interp(t,s,c[:,k]) for k in range(3)],1);c=nd.gaussian_filter1d(c,10,axis=0,mode='nearest')
        r,col,bad,fac=skin(c,t,up,lm(lim),384);print(nm,t[-1],'bad',bad.mean(),c[::100].round(1).tolist(),np.nanmedian(np.where(bad,np.nan,r),1)[::100].round(1));out[nm]=(r,col,bad,c,t,fac)
    ims=[]
    for k,(r,col,bad,c,t,fac) in out.items():
        rf=inpaint(r,bad);cf=inpaint(col,bad);np.savez(f'ig/m_{k}.npz',r=rf,col=cf,bad=bad,c=c,t=t,raw=r)
        h=rf-nd.gaussian_filter(rf,12,mode=['nearest','wrap']);g=np.clip(128+h*220,0,255);im=np.hstack([cf,np.dstack([g]*3)]).astype('u1');Image.fromarray(im.transpose(1,0,2)).save(f'ig/m_{k}.png')
