# Shark and moray: the museum scans, turned to face -Z, thinned to hero detail and given one clean atlas.
# usage: scanfish.py <scan.glb> <old mesh dump prefix> <name> <out dir> <tris>
import sys;from meshkit import *
src,old,name,out,n=sys.argv[1:6];n=int(n)
P,N,C,T=scan(src);O=np.fromfile(old+'.v','<f4').reshape(-1,3).astype(float)
pca=lambda X:np.linalg.eigh(np.cov((X-X.mean(0)).T))[1][:,::-1].T
s=P[::40];A=pca(s);B=pca(O);best=None;tr=cKDTree(O)
for a in(1,-1):
    for b in(1,-1):
        R=np.diag([a,b,a*b*np.sign(np.linalg.det(A)*np.linalg.det(B))])@A;R=B.T@R;q=(s-s.mean(0))@R.T;k=np.ptp(O[:,2])/np.ptp(q[:,2]);q=q*k+O.mean(0)
        for _ in range(25):
            d,i=tr.query(q);X,Y=q-q.mean(0),O[i]-O[i].mean(0);U,S,V=np.linalg.svd(X.T@Y);D=np.diag([1,1,np.sign(np.linalg.det(V.T@U.T))]);r=V.T@D@U.T;k2=(S*np.diag(D)).sum()/(X*X).sum();q=X@r.T*k2+O[i].mean(0)
        e=tr.query(q)[0].mean()
        if best is None or e<best[0]:best=(e,q)
q=best[1];X=np.c_[s,np.ones(len(s))];M=np.linalg.lstsq(X,q,rcond=None)[0];print(name,'fit',best[0]);P=P@M[:3]+M[3];
sP,sC=P,C;P,T=weld(P,T,1e-5);P,T=biggest(P,T);P,T=simplify(P,T,n)
z=(P[:,2].min(),P[:,2].max());k=1/(z[1]-z[0]);c=(z[0]+z[1])/2;f=lambda p:(p-[0,0,c])*k;P=f(P);sP=f(sP)
v,T2,UV=unwrap(P,T);W=2048;tex,cov=bake(UV,T2,P[v],sP,sC,W,W);Nn=normals(P,T);Ps=P[v]
Pl,Tl=simplify(P,T,6000);Pf,Tf=simplify(P,T,1500)
def attr(p,t):                                      # lighter versions borrow the hero's atlas corner by corner
    d,i=cKDTree(Ps[T2].mean(1)).query(p[t].mean(1));
    from collections import defaultdict
    # per corner: nearest hero vertex belonging to the same chart as the face centre
    uv=np.zeros((len(t),3,2));a=UV[T2[i]];b=Ps[T2[i]]
    e1=b[:,1]-b[:,0];e2=b[:,2]-b[:,0];g=np.stack([e1,e2],2);du=np.stack([a[:,1]-a[:,0],a[:,2]-a[:,0]],2)
    for c in range(3):q=p[t[:,c]]-b[:,0];s=np.linalg.pinv(g)@q[...,None];uv[:,c]=a[:,0]+(du@s)[...,0]
    return p[t].reshape(-1,3),uv.reshape(-1,2)
nm=lambda p,t:normals(p,t)[t].reshape(-1,3)
import trimesh
save(out,hv=Ps,hn=Nn[v],huv=UV,hi=T2)
for tag,(p,t) in dict(m=(Pl,Tl),l=(Pf,Tf)).items():
    v2,t2,uv2=v,T2,UV;a,b=attr(p,t);save(out,**{tag+'v':a,tag+'n':nm(p,t),tag+'uv':b});np.arange(len(a)).astype('<i4').tofile(f'{out}/{tag}i')
jpg(f'{out}/albedo.jpg',tex);print(name,'hero',len(T2),'light',len(Tl),'far',len(Tf),'bounds',P.min(0),P.max(0))
im=np.vstack([np.hstack([view(Ps,T2,UV,tex,R) for R in(SIDE,TOP)]),np.hstack([view(Ps,T2,UV,tex,QUART),view(Ps[:],T2[(Ps[T2][:,:,2].mean(1)<-.25)],UV,tex,SIDE)])]);Image.fromarray(im).save(f'{out}/view.jpg')
