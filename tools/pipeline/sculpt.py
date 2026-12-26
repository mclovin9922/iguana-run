# Rebuilds the lizard as a sculpted hero model. The source paints its light and
# its crest into the colour map; this lifts both out:
#  - fits the painted light against the normal map and divides it away
#  - integrates the normal map into a height field and displaces a dense mesh
#  - grows real spines down the back, neck and tail
#  - bakes cavity shading and a tiling scale pattern for close-ups
# Every new vertex is stored as a point on the old mesh plus a push along its
# normal, so it moves with the existing baked animation at no extra size.
# usage: sculpt.py <dumped mesh dir> <albedo> <normal> <out creatures dir>
import numpy as np,sys
from PIL import Image
from scipy import ndimage as nd
from scipy.spatial import cKDTree
D,AL,NM,OUT=sys.argv[1:5]
rd=lambda f,t,w:np.fromfile(f'{D}/{f}',t).reshape(-1,w) if w>1 else np.fromfile(f'{D}/{f}',t)
V=rd('v','<f4',3).astype(float);N=rd('n','<f4',3).astype(float);UV=rd('uv','<f4',2).astype(float);U2=rd('uv2','<f4',2);T=rd('i','<i4',3);C=rd('c','<f4',4)[:,0]
base=(U2[:,0]+U2[:,1]*2048+.5).astype(int)
al=np.asarray(Image.open(AL).convert('RGB')).astype(float)/255;nm=np.asarray(Image.open(NM).convert('RGB')).astype(float)/255*2-1
H,W=al.shape[:2];mask=nd.binary_erosion(al.sum(2)>.09,iterations=2)
# --- painted light
lum=al@[.3,.59,.11];ll=np.log(lum+.02);sm=lambda x,s:nd.gaussian_filter(x*mask,s)/(nd.gaussian_filter(mask*1.,s)+1e-4)
hi=ll-sm(ll,14)
X=np.stack([nm[...,0]-sm(nm[...,0],14),nm[...,1]-sm(nm[...,1],14)],-1)
sel=mask&(lum<.6);k,*_=np.linalg.lstsq(X[sel],hi[sel],rcond=None);print('painted light',k,'explains',1-np.var(hi[sel]-X[sel]@k)/np.var(hi[sel]))
lo=sm(ll,60);mid=sm(ll,5)-sm(ll,60)
flat=lo+mid*.30+(hi-X@k)*.35
# --- height, by integrating the normal map
mz=np.maximum(nm[...,2],.25);gx=-nm[...,0]/mz*mask;gy=nm[...,1]/mz*mask
fx=np.fft.fftfreq(W)*2*np.pi;fy=(np.fft.fftfreq(H)*2*np.pi)[:,None];den=fx**2+fy**2;den[0,0]=1
h=np.real(np.fft.ifft2((-1j*fx*np.fft.fft2(gx)-1j*fy*np.fft.fft2(gy))/den))
h=(h-sm(h,34))*mask;cav=np.clip((h-sm(h,4))/(np.std((h-sm(h,4))[mask])*2.2),-1,1)
e=V[T[:,1]]-V[T[:,0]];eu=UV[T[:,1]]-UV[T[:,0]];px=np.median(np.linalg.norm(e,axis=1)/(np.linalg.norm(eu,axis=1)*W+1e-9));print('texel',px,'relief',np.percentile(h[mask]*px,[1,50,99]))
# --- colour: pale skin between dark scales, then warm mottling
rgb=al/(lum[...,None]+.03);rgb=nd.gaussian_filter(rgb,(3,3,0));rgb/=(rgb@[.3,.59,.11])[...,None]+1e-3
R=np.random.default_rng(4);mot=nd.gaussian_filter(R.normal(size=(H,W)),7,mode='wrap');mot/=mot.std();mot2=nd.gaussian_filter(R.normal(size=(H,W)),2,mode='wrap');mot2/=mot2.std()
L=np.exp(flat+.13*mot+.09*mot2)*(1+.34*cav);out=np.clip(L[...,None]*(.45+.55*rgb),0,1)
keep=(al[...,0]>al[...,1]*1.25)|(al.min(2)>.55)      # mouth, tongue and teeth stay as they are
keep=nd.gaussian_filter(nd.binary_opening(keep,iterations=2)*1.,2)[...,None];out=out*(1-keep)+al*keep
idx=nd.distance_transform_edt(~mask,return_distances=False,return_indices=True);fill=lambda a:a[tuple(idx)]
out=fill(out);h=fill(h);cv=fill(cav)
rgba=np.dstack([out,np.clip(.5+.5*cv,0,1)])
Image.fromarray((rgba[...,:3]*255).astype('u1')).save(f'{OUT}/lizard_albedo.jpg',quality=93)
# --- tiling scales: normal in RG, height in B
n=512;P=[]
for y in range(26):
    for x in range(26):P.append(((x+.5*(y%2)+R.uniform(-.2,.2))/26%1,(y+R.uniform(-.2,.2))/26%1))
P=np.array(P)*n;t=cKDTree(P,boxsize=n);g=np.stack(np.meshgrid(np.arange(n),np.arange(n)),-1).reshape(-1,2)+.5
d,ii=t.query(g%n,k=2);b=((d[:,1]-d[:,0])/(n/26)).reshape(n,n);sh=np.clip(b*1.9,0,1)**.55*(.8+.2*R.random(len(P))[ii[:,0]].reshape(n,n));sh=nd.gaussian_filter(sh,.9,mode='wrap')
gx=(np.roll(sh,-1,1)-np.roll(sh,1,1))*4;gy=(np.roll(sh,-1,0)-np.roll(sh,1,0))*4;l=np.sqrt(gx**2+gy**2+1)
Image.fromarray((np.dstack([.5-.5*gx/l,.5+.5*gy/l,sh])*255).astype('u1')).save(f'{OUT}/scales.png')
Image.fromarray((np.clip(.5+.5*cv,0,1)*255).astype('u1')).save(f'{OUT}/lizard_cavity.jpg',quality=90)
# --- dense mesh. A vertex is (three old vertices, weights)
uid=np.unique(V.round(5),axis=0,return_inverse=True)[1].ravel()
pts=[(i,i,i,1.,0.) for i in range(len(V))];pos=list(V);uvs=list(UV);nor=list(N)
tri=[tuple(t)+(k,) for k,t in enumerate(T)];w={}          # per old triangle barycentrics
W3=[{} for _ in range(len(T))]
for k,t in enumerate(T):
    for c in range(3):W3[k][t[c]]=np.eye(3)[c]
key={};thr=float(sys.argv[5]) if len(sys.argv)>5 else .0085
def long_(a,b):return np.linalg.norm(pos[a]-pos[b])>thr
def split(a,b,k):
    q=(min(a,b),max(a,b))
    if q not in key:
        key[q]=len(pos);pos.append((pos[a]+pos[b])/2);uvs.append((uvs[a]+uvs[b])/2);m=nor[a]+nor[b];nor.append(m/np.linalg.norm(m));bc=(W3[k][a]+W3[k][b])/2;pts.append((*T[k],bc[0],bc[1]))
    m=key[q];W3[k][m]=(W3[k][a]+W3[k][b])/2;return m
for it in range(7):
    new=[];ch=False
    for a,b,c,k in tri:
        if C[T[k][0]]>.5:new.append((a,b,c,k));continue
        s=[long_(a,b),long_(b,c),long_(c,a)];n_=sum(s)
        if n_==0:new.append((a,b,c,k));continue
        ch=True
        while not s[0] or (n_==2 and s[2]):a,b,c=b,c,a;s=s[1:]+s[:1]
        if n_==1:m=split(a,b,k);new+=[(a,m,c,k),(m,b,c,k)]
        elif n_==2:m=split(a,b,k);q=split(b,c,k);new+=[(m,b,q,k),(a,m,q,k),(a,q,c,k)]
        else:m=split(a,b,k);q=split(b,c,k);r=split(c,a,k);new+=[(a,m,r,k),(m,b,q,k),(r,q,c,k),(m,q,r,k)]
    tri=new
    if not ch:break
pos=np.array(pos);uvs=np.array(uvs);nor=np.array(nor);tri=np.array(tri)
u=np.clip(uvs*[W,H]-.5,0,W-1);hs=nd.gaussian_filter(h,1.0);disp=nd.map_coordinates(hs,[u[:,1],u[:,0]],order=1)*px
# curved surface between the old vertices (Phong tessellation), as a push along the normal
P5=np.array([p[:3] for p in pts]);B5=np.array([[p[3],p[4],1-p[3]-p[4]] for p in pts]);cur=np.zeros(len(pos))
for c in range(3):
    dd=((pos-V[P5[:,c]])*N[P5[:,c]]).sum(1);cur-=B5[:,c]*(dd*(N[P5[:,c]]*nor).sum(1))
disp=np.clip(disp*1.25,-.014,.020)+np.clip(cur*.6,-.006,.006)
eye=np.array([C[p[0]] for p in pts]);disp[eye>.5]=0
g=np.unique(pos.round(5),axis=0,return_inverse=True)[1].ravel();disp=(np.bincount(g,disp)/np.bincount(g))[g]     # close the seams
spine=np.zeros(len(pos));side=np.zeros(len(pos))
# --- spines, each vertex anchored to the skin and pushed outwards
back=np.where((N[:,1]>.55)&(np.abs(V[:,0])<.03)&(C<.5))[0];zs=V[:,2]
Cn=V[T].mean(1);tn=np.cross(V[T[:,1]]-V[T[:,0]],V[T[:,2]]-V[T[:,0]]);tn/=np.linalg.norm(tn,axis=1,keepdims=True)+1e-12;tn*=np.sign((tn*N[T].mean(1)).sum(1))[:,None]
top=np.where((tn[:,1]>.2)&(C[T[:,0]]<.5))[0]
def anchor(x,z):
    A=V[T[top]][:,:,[0,2]];a,b_,c=A[:,0],A[:,1],A[:,2];den=(b_[:,1]-c[:,1])*(a[:,0]-c[:,0])+(c[:,0]-b_[:,0])*(a[:,1]-c[:,1]);den=np.where(abs(den)<1e-12,1e-12,den)
    l0=((b_[:,1]-c[:,1])*(x-c[:,0])+(c[:,0]-b_[:,0])*(z-c[:,1]))/den;l1=((c[:,1]-a[:,1])*(x-c[:,0])+(a[:,0]-c[:,0])*(z-c[:,1]))/den;l=np.stack([l0,l1,1-l0-l1],1)
    ok=np.where(l.min(1)>-.02)[0]
    if len(ok)==0:return None
    y=(V[T[top[ok]]][:,:,1]*l[ok]).sum(1);j=ok[y.argmax()];return T[top[j]],l[j],y.max()
# mid line: the highest point across the back, slice by slice
zz=np.arange(-.40,.36,.004);mid=[]
for z in zz:
    q=back[np.abs(zs[back]-z)<.02];mid.append(np.average(V[q,0],weights=np.exp((V[q,1]-V[q,1].max())/.004)) if len(q) else np.nan)
mid=np.array(mid);ok=~np.isnan(mid);mid=nd.gaussian_filter1d(np.interp(zz,zz[ok],mid[ok]),4);cx=lambda z:np.interp(z,zz,mid)
eP=[];eU=[];eD=[];eS=[];eT=[];cnt=0;z=-.385
while z<.34:
    u_=(z+.385)/.725;ht=(.030+.030*np.exp(-((u_-.16)/.13)**2)+.016*np.exp(-((u_-.45)/.16)**2))*(1-u_)**.45*np.clip(u_/.05,.35,1)*R.uniform(.82,1.12);wd=.0046+.0035*(1-u_);ln=.0085+.004*(1-u_);lean=ht*R.uniform(.45,.75)
    b0=len(pos)+len(eP);good=True;rows=[];S_=[(0,1,0),(.35,.80,.12),(.70,.45,.45),(1,.0,1)]
    for f,sc,ba in S_:
        for a in range(6 if f<1 else 1):
            an=a/6*2*np.pi;q=anchor(cx(z)+np.cos(an)*wd*sc,z+np.sin(an)*ln*sc+lean*ba)
            if q is None:good=False;break
            rows.append((q,f*ht-.002,np.cos(an)*(1 if f<1 else 0)))
        if not good:break
    if good:
        cnt+=1
        for (t_,l_,y),dd,sd in rows:eP.append((*t_,l_[0],l_[1]));eU.append(UV[t_].T@l_);eD.append(dd);eS.append(sd if abs(sd)>.01 else .01)
        for r in range(2):
            for a in range(6):
                p,q=b0+r*6+a,b0+r*6+(a+1)%6;eT+=[(p,p+6,q),(q,p+6,q+6)]
        for a in range(6):eT.append((b0+12+a,b0+18,b0+12+(a+1)%6))
    z+=ln*1.55
print('spines',cnt)
pts+=eP;disp=np.r_[disp,eD];uvs=np.vstack([uvs,eU]);side=np.r_[side,eS];spine=np.r_[spine,np.ones(len(eD))*1.];eye=np.r_[eye,np.zeros(len(eD))]
ht_=np.zeros(len(disp));ht_[-len(eD):]=np.clip(np.array(eD)/.05,0,1)
I=np.vstack([tri[:,:3],np.array(eT)]).astype('<i4')
pts=np.array(pts);bi=base[pts[:,:3].astype(int)]
c0=np.c_[bi,disp].astype('<f4');c1=np.c_[pts[:,3:5],side,spine*(1+ht_)].astype('<f4')
B=np.c_[pts[:,3:5],1-pts[:,3]-pts[:,4]];pi=pts[:,:3].astype(int);PP=(V[pi]*B[...,None]).sum(1);NN=(N[pi]*B[...,None]).sum(1);NN/=np.linalg.norm(NN,axis=1,keepdims=True);PP+=NN*disp[:,None]
for nme,a in(('hv',PP),('hn',NN),('huv',uvs)):a.astype('<f4').tofile(f'{D}/{nme}')
c0.tofile(f'{D}/hc0');c1.tofile(f'{D}/hc1');I.tofile(f'{D}/hi');np.c_[eye,ht_*0,ht_*0,ht_*0+1].astype('<f4').tofile(f'{D}/hc')
print('verts',len(PP),'tris',len(I))
