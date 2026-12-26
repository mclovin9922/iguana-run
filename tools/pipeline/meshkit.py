# Shared helpers for building hero models: read scans, simplify, unwrap, bake, bind and preview.
import json,struct,io,numpy as np
from PIL import Image
from scipy.spatial import cKDTree
from scipy import ndimage as nd
Image.MAX_IMAGE_PIXELS=None
CT={5121:'u1',5123:'<u2',5125:'<u4',5126:'<f4'};NC={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}
nrm=lambda v:v/(np.linalg.norm(v,axis=-1,keepdims=True)+1e-12)
def scan(f):
    """points, normals, colours 0..1 and triangles of a GLB, every texture sampled at its own vertices"""
    b=open(f,'rb').read();n=struct.unpack('<I',b[12:16])[0];J=json.loads(b[20:20+n]);B=memoryview(b)[28+n:]
    def acc(i):
        a=J['accessors'][i];v=J['bufferViews'][a['bufferView']];o=v.get('byteOffset',0)+a.get('byteOffset',0);c=NC[a['type']];d=np.dtype(CT[a['componentType']]);st=v.get('byteStride',0) or d.itemsize*c
        return np.ndarray((a['count'],c),d,B,o,(st,d.itemsize)).copy()
    im={}
    def tex(m):
        i=J['textures'][J['materials'][m]['pbrMetallicRoughness']['baseColorTexture']['index']]['source']
        if i not in im:v=J['bufferViews'][J['images'][i]['bufferView']];o=v.get('byteOffset',0);im[i]=np.asarray(Image.open(io.BytesIO(bytes(B[o:o+v['byteLength']]))).convert('RGB')).astype('f4')/255
        return im[i]
    P=[];N=[];C=[];T=[];k=0
    for m in J['meshes']:
        for p in m['primitives']:
            q=p['attributes'];x=acc(q['POSITION']);u=acc(q['TEXCOORD_0']);t=tex(p['material']);h,w=t.shape[:2]
            c=np.stack([nd.map_coordinates(t[...,j],[(u[:,1]%1)*(h-1),(u[:,0]%1)*(w-1)],order=1) for j in range(3)],1)
            P.append(x);N.append(acc(q['NORMAL']));C.append(c);T.append(acc(p['indices']).reshape(-1,3).astype('i8')+k);k+=len(x)
    return np.concatenate(P).astype(float),np.concatenate(N).astype(float),np.concatenate(C),np.concatenate(T)
def weld(P,T,eps):
    k=np.round(P/eps).astype('i8');_,i,j=np.unique(k,axis=0,return_index=True,return_inverse=True);T=j.ravel()[T];T=T[(T[:,0]!=T[:,1])&(T[:,1]!=T[:,2])&(T[:,0]!=T[:,2])];return P[i],T
def normals(P,T):
    n=np.cross(P[T[:,1]]-P[T[:,0]],P[T[:,2]]-P[T[:,0]]);N=np.zeros_like(P)
    for k in range(3):np.add.at(N,T[:,k],n)
    return nrm(N)
def biggest(P,T):
    from scipy.sparse import coo_matrix;from scipy.sparse.csgraph import connected_components as cc
    n=len(P);_,l=cc(coo_matrix((np.ones(len(T)*2),(np.r_[T[:,0],T[:,1]],np.r_[T[:,1],T[:,2]])),(n,n)));b=np.bincount(l[T[:,0]]).argmax();T=T[l[T[:,0]]==b];u,j=np.unique(T,return_inverse=True);return P[u],j.reshape(-1,3)
def simplify(P,T,n):
    import fast_simplification as fs
    if len(T)<=n:return P,T
    P,T=fs.simplify(P.astype('f4'),T.astype('i4'),target_reduction=1-n/len(T));return P.astype(float),T.astype('i8')
def unwrap(P,T,res=2048):
    import xatlas
    a=xatlas.Atlas();a.add_mesh(P.astype('f4'),T.astype('u4'));c=xatlas.ChartOptions();c.max_iterations=2;o=xatlas.PackOptions();o.resolution=res;o.padding=4;o.bilinear=True;a.generate(c,o);v,t,u=a[0];return v.astype(int),t.astype('i8'),u.astype(float)
def raster(UV,T,A,W,H):
    """interpolates per-vertex A over the atlas: returns image and coverage"""
    out=np.zeros((H,W,A.shape[1]));cov=np.zeros((H,W),bool);p=UV*[W,H]-.5;q=p[T];lo=np.floor(q.min(1)).astype(int);hi=np.ceil(q.max(1)).astype(int)
    e1=q[:,1]-q[:,0];e2=q[:,2]-q[:,0];D=e1[:,0]*e2[:,1]-e1[:,1]*e2[:,0]
    sz=(hi-lo+1);
    for s in range(1,int(np.ceil(np.log2(sz.max()+1)))+1):
        m=np.where((sz.max(1)<=2**s)&(sz.max(1)>(2**(s-1) if s>1 else 0))&(np.abs(D)>1e-12))[0]
        if not len(m):continue
        g=np.arange(2**s);gx,gy=np.meshgrid(g,g);gx=gx.ravel();gy=gy.ravel()
        for ch in np.array_split(m,max(1,len(m)*4**s//4000000)):
            x=lo[ch,0][:,None]+gx;y=lo[ch,1][:,None]+gy;dx=x-q[ch,0,0][:,None];dy=y-q[ch,0,1][:,None]
            b=(dx*e2[ch,1][:,None]-dy*e2[ch,0][:,None])/D[ch][:,None];c=(dy*e1[ch,0][:,None]-dx*e1[ch,1][:,None])/D[ch][:,None]
            k=(b>=-.02)&(c>=-.02)&(b+c<=1.02)&(x>=0)&(y>=0)&(x<W)&(y<H);i,j=np.where(k);t=ch[i];b=b[i,j][:,None];c=c[i,j][:,None]
            out[y[i,j],x[i,j]]=A[T[t,0]]*(1-b-c)+A[T[t,1]]*b+A[T[t,2]]*c;cov[y[i,j],x[i,j]]=True
    return out,cov
def dilate(img,cov):
    i=nd.distance_transform_edt(~cov,return_distances=False,return_indices=True);return img[tuple(i)]
def bake(UV,T,P,sP,sC,W,H,k=4):
    """colours the atlas from the nearest scanned points"""
    pos,cov=raster(UV,T,P,W,H);d,i=cKDTree(sP).query(pos[cov],k=k,workers=-1);w=1/(d+1e-6*np.ptp(sP));c=(sC[i]*w[...,None]).sum(1)/w.sum(1)[:,None]
    o=np.zeros((H,W,sC.shape[1]));o[cov]=c;return dilate(o,cov),cov
def bind(Ph,P,N,T):
    """each hero point as a spot on the light mesh plus a push along its interpolated normal"""
    tr=cKDTree(P[T].mean(1));_,c=tr.query(Ph,k=16,workers=-1);best=np.full(len(Ph),1e9);oi=np.zeros((len(Ph),3),int);ob=np.zeros((len(Ph),3));op=np.zeros(len(Ph))
    for j in range(c.shape[1]):
        t=T[c[:,j]];a,b,d=P[t[:,0]],P[t[:,1]],P[t[:,2]];e1=b-a;e2=d-a;q=Ph-a;d11=(e1*e1).sum(1);d12=(e1*e2).sum(1);d22=(e2*e2).sum(1);p1=(q*e1).sum(1);p2=(q*e2).sum(1);D=d11*d22-d12**2+1e-20
        v=(d22*p1-d12*p2)/D;w=(d11*p2-d12*p1)/D;B=np.clip(np.stack([1-v-w,v,w],1),0,1);B/=B.sum(1)[:,None];x=(P[t]*B[...,None]).sum(1);n=nrm((N[t]*B[...,None]).sum(1));h=((Ph-x)*n).sum(1);r=np.linalg.norm(Ph-x-n*h[:,None],axis=1)+abs(h)*.05;m=r<best
        best[m]=r[m];oi[m]=t[m];ob[m]=B[m];op[m]=h[m]
    return oi,ob,op,best
def show(P,N,C,R,sz=(800,420),pad=20):
    q=P@R.T;n=N@R.T;lo,hi=q[:,:2].min(0),q[:,:2].max(0);s=min((sz[0]-pad)/(hi[0]-lo[0]),(sz[1]-pad)/(hi[1]-lo[1]));x=((q[:,0]-(lo[0]+hi[0])/2)*s+sz[0]/2).astype(int);y=(-(q[:,1]-(lo[1]+hi[1])/2)*s+sz[1]/2).astype(int)
    o=np.argsort(q[:,2]);im=np.full((sz[1],sz[0],3),.55);sh=np.clip(n@nrm(np.array([.4,.6,.7])),0,1)*.75+.3
    for a in(0,1):
        for b in(0,1):im[np.clip(y[o]+b,0,sz[1]-1),np.clip(x[o]+a,0,sz[0]-1)]=(C*sh[:,None])[o]
    return (np.clip(im,0,1)*255).astype('u1')
def dense(P,T,n=900000,seed=0):
    r=np.random.default_rng(seed);a=np.linalg.norm(np.cross(P[T[:,1]]-P[T[:,0]],P[T[:,2]]-P[T[:,0]]),axis=1);t=r.choice(len(T),n,p=a/a.sum());u=r.random((n,2));f=u.sum(1)>1;u[f]=1-u[f];return t,np.c_[1-u.sum(1),u]
def view(P,T,UV,tex,R,sz=(800,420),n=900000):
    t,b=dense(P,T,n);N=normals(P,T);p=(P[T[t]]*b[...,None]).sum(1);q=nrm((N[T[t]]*b[...,None]).sum(1));u=(UV[T[t]]*b[...,None]).sum(1);h,w=tex.shape[:2];c=tex[np.clip((u[:,1]*h).astype(int),0,h-1),np.clip((u[:,0]*w).astype(int),0,w-1)];return show(p,q,c,R,sz)
SIDE=np.array([[0,0,1.],[0,1,0],[-1,0,0]]);TOP=np.array([[0,0,1.],[-1,0,0],[0,-1.,0]]);TOP=np.array([[0,0,1.],[1,0,0],[0,1.,0]]);FRONT=np.array([[1.,0,0],[0,1,0],[0,0,1]])*[[1],[1],[1]];FRONT=np.array([[-1.,0,0],[0,1,0],[0,0,-1]])
QUART=nrm(np.array([[-.75,0,.66],[-.2,.95,-.23],[-.63,-.30,-.71]]))
def save(d,**k):
    import os
    os.makedirs(d,exist_ok=True)
    for n,a in k.items():np.asarray(a).astype('<i4' if n in('i','hi') else '<f4').tofile(f'{d}/{n}')
def jpg(p,a,q=91):Image.fromarray((np.clip(a,0,1)*255+.5).astype('u1')).save(p,quality=q)
def bind2(Ph,Nh,P,N,T,group=None,gt=None,strand=None):
    """like bind, but exact in the rest pose: free barycentrics, a push, and the hero normal as an offset in the
    triangle's frame. Points sharing a strand number (a feather, a whisker) all ride on the triangle under its root."""
    oi=np.zeros((len(Ph),3),int);ob=np.zeros((len(Ph),3));best=np.full(len(Ph),1e9);C=P[T].mean(1)
    group=np.zeros(len(Ph),int) if group is None else group;gt=np.zeros(len(T),int) if gt is None else gt
    big=np.linalg.norm(np.cross(P[T[:,1]]-P[T[:,0]],P[T[:,2]]-P[T[:,0]]),axis=1)>2e-7
    def coords(t,x):
        a,e1,e2=P[t[:,0]],P[t[:,1]]-P[t[:,0]],P[t[:,2]]-P[t[:,0]];q=x-a;fn=np.cross(e1,e2);ar=np.linalg.norm(fn,axis=1)+1e-15;fn=fn/ar[:,None];return (np.cross(q,e2)*fn).sum(1)/ar,(np.cross(e1,q)*fn).sum(1)/ar,(q*fn).sum(1),ar
    for g in np.unique(group):
        hs=np.where(group==g)[0];ts=np.where((gt==g)&big)[0];K=min(24,len(ts));_,c=cKDTree(C[ts]).query(Ph[hs],k=K,workers=-1);c=c.reshape(len(hs),K)
        for j in range(K):
            t=T[ts[c[:,j]]];v,w,h,ar=coords(t,Ph[hs]);o=np.maximum(0,np.maximum(np.maximum(-v,-w),v+w-1))*np.sqrt(ar)+abs(h)*.3+(((N[t[:,0]]*Nh[hs]).sum(1)<-.2))*.02
            m=(o<best[hs]);k=hs[m];best[k]=o[m];oi[k]=t[m]
    if strand is not None:
        r=np.where(strand>=0)[0];_,first=np.unique(strand[r],return_index=True);root=np.zeros(strand.max()+1,int);root[np.unique(strand[r])]=r[first];oi[r]=oi[root[strand[r]]]
    v,w,h,_=coords(oi,Ph);ob=np.stack([1-v-w,v,w],1);free=strand>=0 if strand is not None else np.zeros(len(Ph),bool);cl=np.clip(ob,-1.5,2.5);cl[:,0]=1-cl[:,1]-cl[:,2];ob=np.where(free[:,None],ob,cl)
    bn=np.clip(ob,0,1);n=nrm((N[oi]*bn[...,None]).sum(1));x=(P[oi]*ob[...,None]).sum(1);op=((Ph-x)*n).sum(1)
    e=P[oi[:,1]]-P[oi[:,0]];t1=nrm(e-n*(e*n).sum(1)[:,None]);t2=np.cross(n,t1);c=np.stack([(Nh*n).sum(1),(Nh*t1).sum(1),(Nh*t2).sum(1)],1);c[:,0]=np.maximum(c[:,0],.25);z=np.clip(c[:,1]/c[:,0],-1.5,1.5)/1.5;w=np.clip(c[:,2]/c[:,0],-1.5,1.5)/1.5*.49
    err=np.linalg.norm(x+n*op[:,None]-Ph,axis=1);return oi,ob,op,z,w,err
