# spiny-tailed scan into a canonical frame: x right->head, y up from log, z toward viewer (right side)
import numpy as np,sys
from scanload import *
from PIL import ImageDraw
P,N,U,T,img=load('ig/a0c8.glb');c=P.mean(0);w,E=np.linalg.eigh(np.cov((P-c)[::50].T));A=E[:,::-1].T;A[2]=np.cross(A[0],A[1])
q=(P-c)@A.T;n=N@A.T
a=np.asarray(img);col=a[np.clip((U[:,1]%1*a.shape[0]).astype(int),0,1023),np.clip((U[:,0]%1*a.shape[1]).astype(int),0,1023)]
# axes: 0 long(head +), 1 across(top view up), 2 up
np.savez('ig/canon.npz',P=q.astype('f4'),N=n.astype('f4'),U=U.astype('f4'),T=T,C=col)
print(q.min(0),q.max(0))
def view(ax,ay,az,sy,box,sz,name,step=10):
    s=sz[0]/(box[1]-box[0]);H=int((box[3]-box[2])*s);im=np.zeros((H,sz[0],3));zb=np.full((H,sz[0]),-1e9)
    # rasterise by dense triangle sampling
    r=np.random.default_rng(0);X=[];
    for w3 in ([1/3,1/3,1/3],[.6,.2,.2],[.2,.6,.2],[.2,.2,.6],[1,0,0],[.5,.5,0],[0,.5,.5],[.5,0,.5]):
        p=(q[T]*np.array(w3)[None,:,None]).sum(1);nn=(n[T]*np.array(w3)[None,:,None]).sum(1);cc=(col[T].astype(float)*np.array(w3)[None,:,None]).sum(1);X.append((p,nn,cc))
    p=np.concatenate([x[0] for x in X]);nn=np.concatenate([x[1] for x in X]);cc=np.concatenate([x[2] for x in X])
    x=((p[:,ax]-box[0])*s).astype(int);y=((box[3]-p[:,ay])*s).astype(int);z=p[:,az]*sy
    k=(x>=0)&(x<sz[0])&(y>=0)&(y<H);x,y,z,nn,cc=x[k],y[k],z[k],nn[k],cc[k];o=np.argsort(z);L=np.zeros(3);L[az]=sy*.75;L[ay]=.5;L[ax]=.4
    sh=np.clip(nn@L,0,1)[:,None]*1.1+.25;im[y[o],x[o]]=(cc*sh)[o]
    I=Image.fromarray(np.clip(im,0,255).astype('u1'));d=ImageDraw.Draw(I)
    for g in range(int(np.ceil(box[0]/step))*step,int(box[1])+1,step):d.line([((g-box[0])*s,0),((g-box[0])*s,H)],fill=(90,160,255) if g%50 else (255,80,80));d.text(((g-box[0])*s+2,2),str(g),fill=(255,255,0))
    for g in range(int(np.ceil(box[2]/step))*step,int(box[3])+1,step):d.line([(0,(box[3]-g)*s),(sz[0],(box[3]-g)*s)],fill=(90,160,255) if g%50 else (255,80,80));d.text((2,(box[3]-g)*s+2),str(g),fill=(255,255,0))
    I.save(name)
if __name__=='__main__':
    lo,hi=q.min(0),q.max(0)
    view(0,1,2,1,(lo[0],hi[0],lo[1],hi[1]),(2000,0),'ig/top.png')
    view(0,2,1,-1,(lo[0],hi[0],lo[2],hi[2]),(2000,0),'ig/side.png')
    view(0,2,1,1,(lo[0],hi[0],lo[2],hi[2]),(2000,0),'ig/side2.png')
