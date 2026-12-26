# Step 1: rings of rays from centre lines out to the scanned skin.
import numpy as np,trimesh,sys
from PIL import Image
from scipy import ndimage as nd
from scipy.interpolate import CubicSpline
Z=np.load('ig/canon.npz');P=Z['P'].astype(float);T=Z['T'];U=Z['U'];
M=trimesh.Trimesh(P,T,process=False);R=trimesh.ray.ray_pyembree.RayMeshIntersector(M,scale_to_box=False)
def cast(o,d):
    t,i,loc=R.intersects_id(o,d,multiple_hits=False,return_locations=True);r=np.full(len(o),np.nan);tri=np.full(len(o),-1);r[i]=np.linalg.norm(loc-o[i],axis=1);tri[i]=t;return r,tri
def curve(pts,n,ends=True):
    p=np.array(pts,float);s=np.r_[0,np.cumsum(np.linalg.norm(np.diff(p,axis=0),axis=1))];c=CubicSpline(s,p);u=np.linspace(0,s[-1],2000);q=c(u);a=np.r_[0,np.cumsum(np.linalg.norm(np.diff(q,axis=0),axis=1))]
    t=np.linspace(0,a[-1],n);return np.stack([np.interp(t,a,q[:,k]) for k in range(3)],1),t
def frames(c,t,up0):
    tg=np.gradient(c,t,axis=0);tg/=np.linalg.norm(tg,axis=1,keepdims=True);up=np.array(up0,float)
    if up.ndim==1:up=np.tile(up,(len(c),1))
    side=np.cross(tg,up);side/=np.linalg.norm(side,axis=1,keepdims=True);u=np.cross(side,tg);return tg,side,u
SP=[(156,-19,50),(150,-18.7,50),(140,-18,50),(130,-17.5,49),(120,-17,46.5),(110,-15.5,38),(100,-12.5,31),(90,-8,25),(80,-5,20.5),(70,-3.5,17),(60,-3,15.5),(40,-5,16),(20,-5,17.5),(0,-5,20),(-20,-9,20.5),(-40,-16.5,17.5),(-60,-28,13),(-80,-34.5,9.5),(-100,-35,4),(-120,-27.5,0),(-131,-15,1.5),(-135,0,6.5),(-130,12,9),(-118,18.5,13),(-105,18.5,16),(-90,16.5,18.8),(-78,14,20)]
RM=[(0,9),(30,16),(45,20),(80,26),(140,24),(175,16),(230,12),(300,7),(460,4.5)]   # largest believable radius by arc length
if __name__=='__main__':
    c,t=curve(SP,300);print('length',t[-1])
    th=np.linspace(0,2*np.pi,96,endpoint=False)
    for it in range(5):
        tg,si,up=frames(c,t,(0,0,1));lim=np.interp(t,*zip(*RM))
        d=np.cos(th)[None,:,None]*up[:,None]+np.sin(th)[None,:,None]*si[:,None];o=np.repeat(c[:,None],96,1)
        r,_=cast(o.reshape(-1,3),d.reshape(-1,3));r=r.reshape(300,96);bad=~(r<lim[:,None]);
        rr=r.copy()
        for k in range(300):
            g=~bad[k]
            if g.sum()>8:rr[k]=np.interp(th,th[g],r[k][g],period=2*np.pi)
            else:rr[k]=lim[k]*.5
        # recentre on the section's area centroid
        w=rr**3;off=(w[:,:,None]*d).mean(1)/( (rr**2).mean(1)[:,None])*2/3*1.0
        off=nd.gaussian_filter1d(off,3,axis=0);off[bad.mean(1)>.5]*=.3
        print(it,'bad',bad.mean().round(3),'shift',np.linalg.norm(off,axis=1).mean().round(2))
        c=c+off*.8;c=nd.gaussian_filter1d(c,2.5,axis=0,mode='nearest');s=np.r_[0,np.cumsum(np.linalg.norm(np.diff(c,axis=0),axis=1))];t=np.linspace(0,s[-1],300);c=np.stack([np.interp(t,s,c[:,k]) for k in range(3)],1)
    np.savez('ig/spine.npz',c=c,t=t)
    m=(np.clip(rr/lim[:,None],0,1)*200).astype('u1');im=np.dstack([m,m,m]);im[bad]=[255,0,0];Image.fromarray(im.transpose(1,0,2)).resize((1500,480),0).save('ig/rad.png')
    print(np.c_[t,c,rr.mean(1),bad.mean(1)][::12].round(1))
