# Sculpts a swimming Galapagos sea lion from scratch as a distance field, skins it, paints it and animates the flippers.
# usage: sealion.py <out dir>
import sys;from meshkit import *;from skimage.measure import marching_cubes
out=sys.argv[1];rng=np.random.default_rng(3);h=.0030
X,Y,Z=np.meshgrid(np.arange(-.30,.301,h),np.arange(-.20,.15,h),np.arange(-.515,.515,h),indexing='ij',sparse=False);X,Y,Z=(a.astype('f4') for a in(X,Y,Z));aX=np.abs(X)
def cone(a,b,ra,rb,sx=1.,sy=1.,x=None):                 # round cone, optionally squashed
    x=X if x is None else x;a=np.array(a,'f4');b=np.array(b,'f4');d=b-a;L=(d*d).sum();t=np.clip(((x-a[0])*d[0]+(Y-a[1])*d[1]+(Z-a[2])*d[2])/L,0,1);r=ra+(rb-ra)*t
    return np.sqrt(((x-a[0]-t*d[0])/sx)**2+((Y-a[1]-t*d[1])/sy)**2+(Z-a[2]-t*d[2])**2)-r
def smin(a,b,k):q=np.clip(.5+.5*(b-a)/k,0,1);return b+(a-b)*q-k*q*(1-q)
smax=lambda a,b,k:-smin(-a,-b,k)
sph=lambda c,r,sx=1,sy=1,sz=1:np.sqrt(((aX-c[0])/sx)**2+((Y-c[1])/sy)**2+((Z-c[2])/sz)**2)-r
C=[(-.468,-.002,.017),(-.445,.002,.0235),(-.415,.012,.035),(-.385,.017,.041),(-.345,.012,.043),(-.29,.004,.052),(-.22,-.004,.070),(-.13,-.010,.088),(-.02,-.012,.090),(.09,-.006,.074),(.18,0,.052),(.25,.002,.033),(.295,.002,.018)]
from scipy.interpolate import PchipInterpolator as PI
q=np.array(C);zz=np.r_[q[:,0],.312];yc=PI(zz,np.r_[q[:,1],.002])(np.clip(Z[0,0],-.468,.312));rc=PI(zz,np.r_[q[:,2],.0])(np.clip(Z[0,0],-.468,.312));sx=np.interp(Z[0,0],[-.3,-.2],[1.06,.97])   # one smooth hull through the sections
sl=np.sqrt(1+np.gradient(rc,h)**2);D=((np.sqrt((X/sx)**2+((Y-yc)/.97)**2)-rc)/sl).astype('f4');D=smax(D,-(Z+.486),.012);D=smax(D,Z-.312,.01)
D=smin(D,sph((.0125,-.006,-.468),.0145,1,.9,1.1),.010)          # whisker pads
D=smin(D,cone((0,-.020,-.462),(0,-.016,-.415),.0095,.018),.010)   # lower jaw
D=smin(D,sph((0,.006,-.487),.0088,1.15,.8,.8),.006)              # nose
D=smin(D,sph((.021,.034,-.425),.0085,1,.8,1.4),.012)             # brow
D=smin(D,cone((0,.052,-.375),(0,.046,-.33),.006,.012),.020)      # crown
D=smax(D,-sph((.0052,.0085,-.4955),.0030,.7,1.2,1.2),.002)        # nostrils
ml=-.0135-.10*np.maximum(Z+.462,0)+.35*np.maximum(Z+.425,0)
D=D+.0022*np.exp(-((Y-ml)/.0020)**2)*(Z<-.402)*(Z>-.52)          # mouth line
D=smax(D,-sph((.0315,.0225,-.4275),.0088),.003)                  # eye socket
lid=np.abs(sph((.0290,.0222,-.4270),.0100))-.0012;D=smin(D,np.maximum(lid,-(sph((.034,.0222,-.4275),.0075))),.002)
D=smin(D,cone((.0385,.022,-.375),(.0465,.012,-.352),.0036,.0020,1,1,aX),.004)   # ears
for i in range(4):                                                # neck folds
    D=D+.0013*np.cos((Z+.30+i*.026+.12*Y)*2*np.pi/.026)*np.exp(-((Z+.27+i*.02)/.03)**2)*np.clip((.02-Y)/.05,0,1)*.5
SH=np.array([.070,-.042,-.150])
def blade(path,w,t,x):                                            # flat flipper along a path in (x,y,z), thick leading edge
    d=None
    for a,b,wa,wb,ta,tb in zip(path,path[1:],w,w[1:],t,t[1:]):
        a=np.array(a);b=np.array(b);u=b-a;L=(u*u).sum();s=np.clip(((x-a[0])*u[0]+(Y-a[1])*u[1]+(Z-a[2])*u[2])/L,0,1);un=u/np.sqrt(L);nn=nrm(np.array([.30,.93,0])-un*(un@np.array([.30,.93,0])));c=np.cross(un,nn);c*=np.sign(c[2])
        qx=x-a[0]-s*u[0];qy=Y-a[1]-s*u[1];qz=Z-a[2]-s*u[2];o=qx*un[0]+qy*un[1]+qz*un[2];v=qx*nn[0]+qy*nn[1]+qz*nn[2];cc=qx*c[0]+qy*c[1]+qz*c[2];W=wa+(wb-wa)*s;H=(ta+(tb-ta)*s)*(1-.40*np.clip(cc/W,-1,1))
        k=np.sqrt((cc/W)**2+(v/H)**2+(o/W)**2);e=(k-1)*np.minimum(H,W)*np.clip(k,.6,1.6)**0;d=e if d is None else np.minimum(d,e)
    return d
fp=[(.060,-.036,-.150),(.105,-.058,-.128),(.160,-.080,-.092),(.212,-.094,-.040),(.250,-.100,.022)]
F=blade(fp,[.036,.040,.038,.031,.014],[.026,.0165,.0115,.0090,.0068],aX)
sp=np.clip((aX-.09)/.16,0,1);F=F-.0016*np.cos((Z-.62*aX)*2*np.pi/.0155)*sp*np.clip((.25-aX)/.03,0,1)*(Y>-.2)         # finger bones
D=smin(D,F,.022)
hp=[(.016,0,.270),(.032,-.002,.325),(.052,-.004,.385),(.072,-.005,.440)]
G=None
for a,b,wa,wb,ta,tb in zip(hp,hp[1:],[.017,.022,.028],[.022,.028,.032],[.014,.009,.0065],[.0095,.0075,.0060]):
    a=np.array(a);b=np.array(b);u=b-a;L=(u*u).sum();s=np.clip(((aX-a[0])*u[0]+(Y-a[1])*u[1]+(Z-a[2])*u[2])/L,0,1);qx=aX-a[0]-s*u[0];qy=Y-a[1]-s*u[1];qz=Z-a[2]-s*u[2];W=wa+(wb-wa)*s;H=ta+(tb-ta)*s;e=(np.sqrt((qx/W)**2+(qz/W)**2+(qy/H)**2)-1)*np.minimum(W,H);G=e if G is None else np.minimum(G,e)
toe=np.clip((Z-.39)/.06,0,1);G=G+toe*.0030*(1-np.cos((aX-.24*(Z-.27)-.015)*2*np.pi/.0125))*.8
D=smin(D,G,.014)
lp=lambda a,s:nd.gaussian_filter(rng.normal(size=a.shape).astype('f4'),s)
no=lp(D,3);no/=no.std();nb=lp(D,9);nb/=nb.std();D=D+.00045*no+.0002*nb
P,T,_,_=marching_cubes(D,0,spacing=(h,h,h));P=P+[-.30,-.20,-.515];P,T=weld(P,T[:,::-1] if False else T,1e-6);P,T=biggest(P,T)
if (normals(P,T)*(P-[0,0,0]))[np.abs(P[:,2])<.1].sum()<0:T=T[:,::-1]
P,T=simplify(P,T,46000)
# --- paint: colours for a dense cloud of points, then baked like a scan
t,b=dense(P,T,1500000);N=normals(P,T);sP=(P[T[t]]*b[...,None]).sum(1);sN=nrm((N[T[t]]*b[...,None]).sum(1));x=np.abs(sP[:,0]);y=sP[:,1];z=sP[:,2]
g=lambda sc,s:(lambda f:nd.map_coordinates(f,[(sP[:,0]*sc[0])%48,(y*sc[1])%48,(z*sc[2])%96],order=1,mode='wrap'))((lambda a:a/a.std())(nd.gaussian_filter(rng.normal(size=(48,48,96)),s,mode='wrap')))
fur=g((1500,1500,420),1.0);mot=g((160,160,110),2.0);big=g((60,60,40),2.5)
flip=np.clip(np.maximum((x-.095)/.03,(z-.30)/.03),0,1);face=np.clip((-.40-z)/.05,0,1);back=np.clip(sN[:,1]*.6+.5,0,1)
c=np.array([.235,.155,.100])*(1+.10*fur+.10*mot+.12*big)[:,None];c=c*(.72+.0*back)[:,None]+(np.array([.40,.285,.19])*(1+.10*fur)[:,None])*((1-back)**1.5*.75)[:,None]
c=c*(1-flip[:,None])+flip[:,None]*np.array([.085,.072,.066])*(1+.12*mot+.05*fur)[:,None]
c=c*(1-.35*face[:,None])+.35*face[:,None]*np.array([.43,.33,.24]);dk=lambda cx,cy,cz,r:np.exp(-(((x-cx)**2+(y-cy)**2+(z-cz)**2)/r**2))[:,None]
c=c*(1-.88*dk(0,.007,-.492,.011));c=c*(1-.55*dk(.033,.0225,-.4275,.0125));ml=-.0135-.10*np.maximum(z+.462,0)+.35*np.maximum(z+.425,0);c=c*(1-.6*(np.exp(-((y-ml)/.0024)**2)*(z<-.402))[:,None])
for i in range(3):                                                                 # follicles
    for j in range(5):c=c*(1-.6*dk(.0155+.0035*(i%2),-.003-.0045*i,-.483+.0062*j,.0013))
v,T2,UV=unwrap(P,T);tex,_=bake(UV,T2,P[v],sP,np.clip(c,.01,1),2048,2048);Ps=P[v];Ns=N[v];eye=np.zeros(len(Ps))
# eyes and whiskers are separate little meshes painted from reserved corners of the atlas
A=[Ps];AN=[Ns];AU=[UV];AT=[T2];AE=[eye];n=len(Ps);tex[:12,:12]=[.30,.26,.21]
for s in(1,-1):
    u=np.linspace(0,np.pi*.75,12);a=np.linspace(0,2*np.pi,19);dv=nrm(np.array([s*.80,.18,-.55]));e1=nrm(np.cross(dv,[0,1,0]));e2=np.cross(e1,dv);q=np.cos(u)[:,None,None]*dv+np.sin(u)[:,None,None]*(np.cos(a)[None,:,None]*e1+np.sin(a)[None,:,None]*e2);p=np.array([s*.0268,.0222,-.4262])+q*.0090
    i=(np.arange(11)[:,None]*19+np.arange(18)).ravel();tt=np.vstack([np.c_[i,i+1,i+19],np.c_[i+1,i+20,i+19]]);A.append(p.reshape(-1,3));AN.append(q.reshape(-1,3));AU.append(np.full((228,2),.003));AT.append(tt+n);AE.append(np.ones(228));n+=228
    for k in range(17):
        i,j=k%3,k//3;o=np.array([s*(.0165+.0035*(i%2)),-.003-.0045*i,-.483+.0060*j]);L=rng.uniform(.045,.085);d0=nrm(np.array([s*.9,-.25-.12*i,.15+.10*j]));m=6;w=np.linspace(0,1,m);q=o+d0*(w*L)[:,None]+np.array([0,-.35,.55])*(w**2*L*.55)[:,None];r=.00055*(1-w*.85)
        ring=np.stack([q+np.outer(r,f) for f in(np.array([0,1,0.]),np.array([.87*s,-.5,0]),np.array([-.87*s,-.5,0]))],1).reshape(-1,3);tt=[]
        for a in range(m-1):
            for b_ in range(3):p0=a*3+b_;p1=a*3+(b_+1)%3;tt+=[[p0,p1,p0+3],[p1,p1+3,p0+3]]
        A.append(ring);AN.append(np.tile([0,1.,0],(len(ring),1)));AU.append(np.full((len(ring),2),.003));AT.append(np.array(tt)+n);AE.append(np.zeros(len(ring)));n+=len(ring)
SD=np.concatenate([np.full(len(a),i-1) for i,a in enumerate(A)]);H,HN,HU,HT,HE=np.vstack(A),np.vstack(AN),np.vstack(AU),np.vstack(AT),np.concatenate(AE)
# --- light mesh, animation and binding
Pl,Tl=simplify(P,T,5200);Pf,Tf=simplify(P,T,1300)
def corner(p,t):
    d,i=cKDTree(Ps[T2].mean(1)).query(p[t].mean(1));a=UV[T2[i]];b=Ps[T2[i]];g=np.stack([b[:,1]-b[:,0],b[:,2]-b[:,0]],2);du=np.stack([a[:,1]-a[:,0],a[:,2]-a[:,0]],2);return np.stack([a[:,0]+(du@(np.linalg.pinv(g)@(p[t[:,c]]-b[:,0])[...,None]))[...,0] for c in range(3)],1).reshape(-1,2)
FR=16
def pose(p,k):
    q=2*np.pi*k;p=p.copy();s=np.sign(p[:,0]);ax=np.abs(p[:,0]);w=np.clip((ax-.066)/.18,0,1)*np.clip((p[:,2]+.26)/.05,0,1)*np.clip((.16-p[:,2])/.05,0,1)*(p[:,1]<.01)
    a=(.62*np.sin(q)-.10)*w**.55+.50*np.sin(q-1.1)*w**2;ex=ax-.066;y0=-.042;c,sn=np.cos(a),np.sin(a);yy=p[:,1]-y0;m=w>0;nx=np.where(m,.066+ex*c-yy*sn,ax);ny=np.where(m,y0+ex*sn+yy*c,p[:,1]);p[:,0]=s*nx;p[:,1]=ny;p[:,2]+=.05*np.cos(q)*w
    hw=np.clip((p[:,2]-.27)/.2,0,1);p[:,1]+=.050*np.sin(q*1-1.9)*hw**1.4;p[:,0]*=1+.18*np.sin(q-1.9)*hw;return p
fr=np.stack([pose(Pl,i/FR) for i in range(FR+1)]);fn=np.stack([normals(f,Tl) for f in fr]);oi,ob,op,z_,w_,er=bind2(H,HN,Pl,normals(Pl,Tl),Tl,strand=SD);print('bind worst',er.max(),np.percentile(er,99))
d,i=cKDTree(Pl).query(Pf);fid=i
save(out,pos=fr,nrm=fn,hv=H,hn=HN,huv=HU,hi=HT,hc=np.c_[HE,HE*0,HE*0,HE*0+1],hc0=np.c_[oi,op],hc1=np.c_[ob[:,:2],z_,w_],muv=corner(Pl,Tl),mi=Tl.ravel(),lv=0);Tl.ravel().astype('<f4').tofile(out+'/mid');fid[Tf].ravel().astype('<f4').tofile(out+'/lid');corner(Pf,Tf).astype('<f4').tofile(out+'/luv')
jpg(out+'/albedo.jpg',tex);print('sea lion hero',len(HT),'light',len(Tl),'far',len(Tf),H.min(0),H.max(0))
hd=HT[H[HT][:,:,2].mean(1)<-.36];HTX=tex.copy()
im=np.vstack([np.hstack([view(H,HT,HU,tex,R) for R in(SIDE,TOP)]),np.hstack([view(H,HT,HU,tex,QUART),view(H,hd,HU,tex,QUART)]),np.hstack([show(fr[4],fn[4],np.full((len(Pl),3),.5),FRONT),show(fr[12],fn[12],np.full((len(Pl),3),.5),FRONT)])]);Image.fromarray(im).save(out+'/view.jpg')
