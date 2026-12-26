# Builds a Galapagos hawk from scratch, feather by feather, on a jointed wing.
# Length 1 (beak at -Z), half span about 1.05. Frames: 0-16 flap, 17 glide, 18 stoop, 19 strike, 20-36 flap with the feet closed round prey.
# usage: hawk.py <out dir>
import sys;from meshkit import *;from scipy.interpolate import PchipInterpolator as PI
out=sys.argv[1];rng=np.random.default_rng(7);up=np.array([0,1.,0]);V=lambda *a:np.array(a,float)
def rot(v,ax,a):
    ax=nrm(np.asarray(ax,float));c,s=np.cos(a),np.sin(a);return v*c+np.cross(ax,v)*s+ax*(v@ax)[...,None]*(1-c) if np.ndim(v)>1 else v*c+np.cross(ax,v)*s+ax*(v@ax)*(1-c)
lerp=lambda a,b,t:a+(b-a)*t
# --- body sections: z, centre height, half width, half height
Q=np.array([(-.470,.030,.004,.004),(-.462,.031,.020,.021),(-.445,.033,.031,.032),(-.420,.036,.0395,.040),(-.395,.036,.0425,.042),(-.365,.031,.043,.042),(-.330,.022,.048,.047),(-.280,.008,.066,.062),(-.220,-.004,.085,.080),(-.150,-.010,.095,.090),(-.07,-.009,.093,.086),(.01,-.003,.081,.073),(.08,.004,.063,.054),(.15,.010,.044,.034),(.21,.012,.030,.020),(.25,.012,.012,.009)])
bc,bw,bh=[PI(Q[:,0],Q[:,i]) for i in(1,2,3)]
def body(u,a):                                                             # u 0..1 nose to tail, a from the spine round
    z=-.470+.72*u;hd=np.clip((-.36-z)/.05,0,1);x=np.sin(a)*bw(z);y=np.cos(a)*bh(z);ea=np.abs((a+np.pi)%(2*np.pi)-np.pi)
    k=1+.13*np.exp(-((z+.438)/.013)**2-((ea-.98)/.20)**2)-.17*np.exp(-((z+.434)/.0095)**2-((ea-1.42)/.22)**2)-.08*np.exp(-((z+.455)/.010)**2-((ea-1.45)/.35)**2)-.03*hd*np.exp(-(ea/.5)**2)   # brow, socket, lores, flat crown
    return np.stack([x*k,bc(z)+y*k,z],-1)
# --- the wing, right side (+x). Pose: flap angles of the three joints, fold 0..1, twist
SH=V(.070,.045,-.225)
def bones(p):
    f=p['fold'];a1,a2,a3=p['flap']
    d=[rot(rot(V(.97,0,.24),up,-f*1.10),V(0,0,1),a1),None,None]
    h=rot(V(.92,0,-.39),up,f*1.15-0*f);d[1]=rot(rot(h,V(0,0,1),a2),V(0,0,1),a1);d[2]=rot(rot(V(.985,0,.17),up,-f*1.30),V(0,0,1),a3+a2+a1)
    j=[SH];
    for q,l in zip(d,(.27,.30,.155)):j.append(j[-1]+q*l)
    n=[nrm(rot(up,V(0,0,1),x)) for x in(a1,a1+a2,a1+a2+a3)];tw=p.get('twist',0.);n=[rot(m,q,tw*(i+1)/3) for i,(m,q) in enumerate(zip(n,d))];return j,d,n
def feather(R,d,n,L,W,t,s,kind,bend=0.,roll=0.,cup=.10,em=0):
    t=np.asarray(t,float);d=nrm(d);n=nrm(n-d*(n@d));side=np.cross(d,n);n2=n*np.cos(roll)+side*np.sin(roll);side=side*np.cos(roll)-n*np.sin(roll)
    w=np.minimum(1,(t/.14+.12)**.7)*np.sqrt(np.clip(1-.985*(np.clip((t-.72)/.28,0,1))**2.2,0,1));lead=1.;trail=1.
    if kind=='p':w=w*lerp(1,np.interp(t,[0,.42,.58,1],[1,1,.68,.62]),em);lead,trail=.42,1.35
    elif kind=='s':lead,trail=.75,1.15
    x=np.where(s>0,s*lead,s*trail)*w*W;c=R+d*(L*t)[...,None]+n*(bend*L*t**2)[...,None]+side*x[...,None]-n2*(cup*np.abs(s)**2*W*w)[...,None];return c
WS=1                                                                       # which wing, mirrored at the end
FE=[]
HD=np.degrees([np.arctan2(.24,.97),np.arctan2(-.39,.92),np.arctan2(.17,.985)])   # where each bone points when the wing is open, from straight out toward the tail
_J=bones(dict(fold=0,flap=(0,0,0)))[0];edge=PI([0,.10,.33,.62,.70],[.045,.055,.060,.050,.045])                       # the smooth trailing edge
def flight(k,i,b,at,head,L,W,fo,**q):
    R=lerp(_J[b],_J[b+1],at);L=L or (edge(R[0])-R[2])/np.sin(np.radians(head));FE.append(dict(k=k,i=i,b=b,at=at,L=L,W=W,ex=np.radians(head-HD[b]),fo=np.radians(fo),em=q.get('em',0)))
for i in range(10):flight('p',i,2,.04+.96*i/9,np.interp(i,[0,2,4,7,8,9],[83,72,58,33,24,14]),np.interp(i,[0,2,4,6,7,8,9],[.345,.365,.395,.430,.430,.400,.340]),.034,np.interp(i,[0,9],[16,2]),em=np.clip((i-3)/2,0,1))
for i in range(14):flight('s',i,1,.98-i/13*.96,np.interp(i,[0,13],[84,93]),0,.031,np.interp(i,[0,13],[34,60]))
for i in range(6):flight('s',14+i,0,.93-i/5*.85,np.interp(i,[0,5],[92,90]),0,.034,np.interp(i,[0,5],[14,4]))
def fdir(f,p,j,d,n):                                                       # feathers fan by turning toward the tail about the wing's own normal
    a=lerp(f['ex'],f['fo'],p['fold']);return rot(d[f['b']],n[f['b']],-a)
def wing_feather(f,p,B,t,s):
    j,d,n=B;R=lerp(j[f['b']],j[f['b']+1],f['at']);nn=n[f['b']];dr=fdir(f,p,j,d,n);o=.0011*(f['i'] if f['k']=='p' else 9-f['i']*.5)
    lo=p.get('load',0.)*(1.5 if f['k']=='p' else .5);return feather(R+nn*(o-.004),dr,nn,f['L'],f['W'],t,s,f['k'],bend=-.05+lo*.20,roll=-.10,em=f['em'])
def sheet(p,B,u,v):                                                        # arm and coverts: u along the wing 0..1, v from trailing top (0) round the front (.5) to trailing underside (1)
    j,d,n=B;U=np.array([0,.30,.62,.80,1.]);k=[j[0]-d[0]*.03,j[1],lerp(j[1],j[2],.72),j[2],j[3]];fr=lambda q,b,L:q+rot(d[b],n[b],-lerp(q_ex[b],q_fo[b],p['fold']))*L
    q_ex=np.radians([72,118,62]);q_fo=np.radians([10,45,9]);tr=[fr(k[0],0,.175),fr(k[1],1,.165),fr(k[2],1,.155),fr(k[3],2,.135),fr(k[4],2,.055)]
    str_=lerp(j[0],j[2],.36);ld=[k[0]+V(0,0,-.012),lerp(k[1],str_,.80*(1-p['fold']*.8))-V(0,.004,0),lerp(k[2],lerp(j[0],j[2],.80),.55*(1-p['fold']*.7)),k[3]+nrm(d[2]-d[1])*.012+V(0,0,-.010),k[4]+d[2]*.012]
    nn=[n[0],nrm(n[0]+n[1]),n[1],nrm(n[1]+n[2]),n[2]];I=lambda a:np.stack([PI(U,np.array(a)[:,c])(u) for c in range(3)],-1);Ld,Tr,Nn=I(ld),I(tr),nrm(I(nn));th=np.interp(u,U,[.030,.021,.017,.0125,.006])
    c=np.abs(2*v-1);c=1-c;c=c**1.35 if False else c;x=np.where(v<.5,1-2*v,2*v-1);prof=np.sqrt(np.clip(1-x,0,1))*(1-x*.0)*np.where(x>.0,(1-x)**.25,1);h=np.where(v<.5,1.,-.62)*np.sqrt(np.clip(x,0,1))*np.clip(1-x,0,1)*2.2;return Ld+(Tr-Ld)*x[...,None]+Nn*(th*h)[...,None]+Nn*(.006*x)[...,None]
_=0
TF=[dict(i=i,a=np.radians((i-5.5)*1.0),L=np.interp(abs(i-5.5),[0,5.5],[.335,.318]),W=.030) for i in range(12)]
def tail_feather(f,p,t,s):
    sp=p['tail'];a=f['a']*lerp(1.2,8.6,sp);d=rot(V(np.sin(a),0,np.cos(a)),V(1,0,0),p.get('tilt',0.));R=V(.0035*(f['i']-5.5),.012,.175);return feather(R+up*(.0012*(5.5-abs(f['i']-5.5))),d,rot(up,V(1,0,0),p.get('tilt',0.)),f['L'],f['W'],t,s,'t',bend=-.03,roll=.07*np.sign(f['i']-5.5))
# --- legs: s side, q 0 thigh/shank, 1 tarsus, 2.. toes
TOE=[(0.,.074),(.62,.058),(-.62,.060),(np.pi,.050)]
GK=1.95/2.25;GR=.0425;GAX=.081;GO=(0,-.3693,.116)                        # lizard scale in hawk lengths, grip radius, rib axis height, lizard origin
def leg(p,s,q,u,a):
    e=p['legs'];hip=V(s*.040,-.050,.030);k=hip+lerp(V(s*.012,-.030,-.050),V(s*.018,-.060,-.075),e);h=k+lerp(V(0,.004,.105),V(s*.008,-.085,.030),e);f=h+lerp(V(0,.010,.105),V(s*.012,-.085,-.055),e);gr=p.get('grip',0.)
    if gr:                                                                 # closed round a lizard's ribs, one foot behind the other: numbers shared with view/grip.gd
        zf=(-.205 if s>0 else -.110)*GK+GO[2];f=V(0,GAX*GK+GO[1]+GR*GK,zf);h=f+V(s*.022,.082,.050);k=V(s*.056,-.108,h[2]-.078)
    cs=np.cos(a)[...,None];sn=np.sin(a)[...,None]
    def tube(c,r,ref):
        t=nrm(np.gradient(c,axis=0));sd=nrm(np.cross(t,np.broadcast_to(ref,t.shape)));w=np.cross(sd,t);return c[:,None]+r[:,None,None]*(cs*w[:,None]+sn*sd[:,None])
    x=u[:,0] if u.ndim>1 else u
    if q==0:
        c=np.where(x[:,None]<.4,lerp(hip,k,(x/.4)[:,None]),lerp(k,h,((x-.4)/.6)[:,None]));return tube(c,np.interp(x,[0,.2,.45,.8,1],[.034,.040,.034,.018,.0095]),V(1,0,0))
    if q==1:return tube(lerp(h,f,x[:,None]),np.interp(x,[0,.1,.5,.9,1],[.0088,.0082,.0068,.0082,.0092]),V(1,0,0))
    if gr and q>=2:
        sd,fs=[(1,-1),(1,1),(-1,-1),(-1,1)][q-2];ph=2.15*x;rr=GR+.0050*np.exp(-((x-.72)/.10)**2)-.0140*np.clip((x-.80)/.20,0,1)**1.6;st=np.clip(ph/1.3,0,1);zl=fs*(.010+.026*st*st*(3-2*st))*np.clip(x/.08,0,1);r=np.interp(x,[0,.15,.3,.45,.60,.66,.72,.86,1],[.0100,.0094,.0102,.0088,.0096,.0074,.0066,.0044,.0002])
        return tube(np.stack([sd*np.sin(ph)*rr*GK,(GAX+np.cos(ph)*rr)*GK+GO[1],zl*GK+f[2]],1),r,V(0,0,1))
    ya,L=TOE[q-2];ax=nrm(f-h);fw=nrm(np.cross(np.cross(ax,lerp(V(0,-1.,0),V(0,.25,-1.),e)),ax));g=rot(fw,ax,ya*s*(.5+.5*e));c0=lerp(.95,.05,e)*(1 if q<5 else .8);an=c0*x*1.1+np.clip((x-.62)/.38,0,1)**1.3*1.65+.15;st=np.gradient(x)*L*1.35;dv=g[None]*np.cos(an)[:,None]+ax[None]*np.sin(an)[:,None];c=f+np.cumsum(dv*st[:,None],0)-dv[0]*st[0];r=np.interp(x,[0,.15,.3,.45,.60,.66,.72,.86,1],[.0072,.0066,.0072,.0060,.0066,.0055,.0050,.0032,.0002]);return tube(c,r,np.cross(g,ax)+1e-4)
def beak(q,u,a):                                                           # 0 upper, 1 lower
    if q==0:
        z=np.interp(u,[0,.45,.8,1],[-.448,-.484,-.4985,-.4965]);y=np.interp(u,[0,.25,.45,.65,.8,.9,1],[.0270,.0285,.0265,.0205,.0125,.0050,-.0040]);w=np.interp(u,[0,.45,.8,1],[.0160,.0112,.0052,.0003]);h=np.interp(u,[0,.45,.8,1],[.0165,.0130,.0065,.0003]);c,s=np.cos(a),np.sin(a);tn=np.interp(u,[0,.4,.75,1],[0,.2,.95,1.45]);yy=c*h;return np.stack([s*w,y+yy*np.cos(tn),z-yy*np.sin(tn)],-1)
    z=np.interp(u,[0,1],[-.446,-.4870]);y=np.interp(u,[0,.7,1],[.0140,.0135,.0150]);r=np.interp(u,[0,.6,1],[.0125,.0085,.0004]);return np.stack([np.sin(a)*r,y+np.cos(a)*r*.55,z],-1)
# --- assembly -------------------------------------------------------------
# atlas cells in pixels: x0,y0,w,h; feathers run left to right
CELL=dict(p=(0,0,1024,220),s=(0,224,1024,200),t=(1028,0,1016,200),c=(1028,204,340,200),b=(1372,204,340,200),h=(1716,204,328,200),body=(0,432,1024,620),sheet=(1028,412,1016,640),leg=(0,1060,700,200),toe=(704,1060,700,200),beak=(1408,1060,300,200),low=(1712,1060,300,200),under=(0,1264,1024,200))
def uvc(k,u,v):x,y,w,h=CELL[k];return np.stack([(x+3+u*(w-6))/2048,(y+3+v*(h-6))/2048],-1)
def tri(nr,nc,b,fl):
    i=(np.arange(nr-1)[:,None]*nc+np.arange(nc-1)).ravel()+b;t=np.vstack([np.c_[i,i+1,i+nc],np.c_[i+1,i+nc+1,i+nc]]);return t[:,::-1] if fl else t
def parts(lv):                                                             # name, grid, evaluator; lv 0 light, 1 hero
    H=lv==1;P=[];g=lambda nr,nc,a=0.,b=1.:np.meshgrid(np.linspace(0,1,nr),np.linspace(a,b,nc),indexing='ij')
    u,v=g(*( (90,45) if H else (24,15)));u=u**1.0;P.append(('body',u,v,lambda p,B,u=u,v=v:body(u,v*2*np.pi-np.pi),uvc('body',u,v),False,False))
    for s in(1,-1):
        u,v=g(*((40,41) if H else (13,13)));P.append(('sheet%d'%s,u,v,lambda p,B,u=u,v=v,s=s:sheet(p,B,u,v)*[s,1,1],uvc('sheet',u,v),s<0,False))
        for fi,f in enumerate(FE):
            t,w=g(*((13,7) if H else (5,3)),-1.,1.);k=f['k'];P.append(('f%d_%d'%(s,fi),t,w,lambda p,B,t=t,w=w,f=f,s=s:wing_feather(f,p,B,t,w)*[s,1,1],uvc(k,t,(w+1)/2),s<0,True))
        for q in range(6):
            nr,nc=((14,13),(12,11))[min(q,1)] if H else ((5,6),(4,5))[min(q,1)];nr=nr if q<2 else (18 if H else 6);u,v=g(nr,nc);P.append(('leg%d_%d'%(s,q),u,v,lambda p,B,u=u,v=v,s=s,q=q:leg(p,s,q,u,(v[0]*2*np.pi)[None]),uvc('leg' if q==0 else 'toe',u if q==0 else u*.6 if q==1 else u*.999,v),False,False))
    for f in TF:t,w=g(*((13,7) if H else (5,3)),-1.,1.);P.append(('t%d'%f['i'],t,w,lambda p,B,t=t,w=w,f=f:tail_feather(f,p,t,w),uvc('t',t,(w+1)/2),False,True))
    for q in(0,1):u,v=g(*((18,17) if H else (6,7)));P.append(('beak%d'%q,u,v,lambda p,B,u=u,v=v,q=q:beak(q,u,v*2*np.pi-np.pi),uvc('beak' if q==0 else 'low',u,v),False,False))
    return P
def build(PT,p):
    B=bones(p);return [f(p,B).reshape(-1,3) for _,_,_,f,_,_,_ in PT]
def index(PT):
    T=[];G=[];b=0
    for gi,(_,u,v,_,_,fl,_) in enumerate(PT):t=tri(*u.shape,b,fl);T.append(t);G.append(np.full(len(t),gi));b+=u.size
    return np.vstack(T),np.concatenate(G)
base=dict(fold=0.,flap=(.10,-.04,-.03),twist=0.,load=.35,tail=.45,tilt=0.,legs=0.)
def flap(k,legs=0.):
    q=2*np.pi*k;s=np.sin(q);up_=np.clip(-np.cos(q),0,1)                    # wing beats down as sin falls; folds a little on the way up
    dn=np.clip(np.sin(q-np.pi/2+np.pi),0,1);rise=np.clip(np.cos(q),0,1);return dict(fold=.42*rise**1.2,flap=(.62*s+.10,.28*np.sin(q-.75)-.05,.42*np.sin(q-1.35)),twist=-.30*np.cos(q),load=1.0*np.clip(-np.cos(q-.2),-.5,1),tail=.5+.2*s,tilt=.05*np.cos(q),legs=legs)
POSE=[flap(i/16) for i in range(17)]+[base,dict(fold=1.0,flap=(.20,-.12,-.06),twist=0,load=0.,tail=.05,tilt=0.,legs=.12),dict(fold=.18,flap=(.72,-.08,.12),twist=.45,load=1.1,tail=1.,tilt=.42,legs=1.)]+[dict(flap(i/16,.72),grip=1.) for i in range(17)]
rest=dict(base)
def orient(PT):                                                            # wind every part outward, feathers upward
    o=[]
    for (n_,u,v,f,c,fl,fe),p in zip(PT,build(PT,rest)):
        q=p.reshape(*u.shape,3);s=(normals(p,tri(*u.shape,0,False)).reshape(*u.shape,3)*((V(0,1,0) if fe else q-q[:,:-1].mean(1,keepdims=True)))).sum();o.append((n_,u,v,f,c,s<0,fe))
    return o
L=orient(parts(0));T,G=index(L);Hh=orient(parts(1));TH,GH=index(Hh)
fr=[];fn=[]
def pnormals(PT,P,T):
    N=normals(P,T);b=0
    for n_,u,v,_,_,_,fe in PT:                                             # close the seams of the tubes
        nr,nc=u.shape;q=N[b:b+u.size].reshape(nr,nc,3)
        if not fe and not n_.startswith('sheet'):m=nrm(q[:,0]+q[:,-1]);q[:,0]=m;q[:,-1]=m
        b+=u.size
    return N
sgn=None
for p in POSE:
    P=np.vstack(build(L,p));N=pnormals(L,P,T);fr.append(P);fn.append(N)
P0=np.vstack(build(L,rest));N0=pnormals(L,P0,T)
H0=np.vstack(build(Hh,rest));HN=pnormals(Hh,H0,TH);HU=np.vstack([x[4].reshape(-1,2) for x in Hh]);gv=np.concatenate([np.full(x[1].size,i) for i,x in enumerate(Hh)])
# hero feather detail: a raised shaft, ragged splits along the vanes
b=0
for n_,u,v,_,_,_,fe in Hh:
    if fe:
        q=H0[b:b+u.size].reshape(*u.shape,3);n=HN[b:b+u.size].reshape(*u.shape,3);q+=n*(.0022*np.exp(-(v/.12)**2)*(1-u*.8))[...,None];e=(rng.random(u.shape)<.10)*(np.abs(v)>.99)*(u>.25)*(u<.95);q-=(q-q[:,3:4])*(e*rng.uniform(.10,.30,u.shape))[...,None]
    b+=u.size
HN=pnormals(Hh,H0,TH)
# --- plumage: small overlapping feathers on the body and over the wing
A=[H0];AN=[HN];AU=[HU];AT=[TH];AG=[gv];nn=len(H0);NM=[x[0] for x in L]
def tuft(p,n,d,ln,w,lift,cell,grp,big=False):
    global nn
    n=nrm(n);d=nrm(d-n*(d@n));sd=np.cross(d,n);tt=np.array([0,.35,.7,.92,1.]) if big else np.array([0,.45,.82,1.]);wd=np.array([.55,1,.92,.55,.06]) if big else np.array([.6,1,.72,.08]);s=np.array([-1,0,1.])
    q=(p+d*(tt*ln)[:,None]+n*(lift*tt**1.5)[:,None])[:,None]+sd*(wd[:,None]*s*w)[...,None]+n*((1-np.abs(s))*w*.22*wd[:,None])[...,None];q=q.reshape(-1,3);t=tri(len(tt),3,0,True);N=normals(q,t)
    if (N@n).sum()<0:t=t[:,::-1];N=-N
    N=nrm(N*.75+n*.35);v=rng.random()*.0;A.append(q);AN.append(N);AU.append(uvc(cell,np.repeat(tt[:,None],3,1),np.repeat((s+1)[None]/2,len(tt),0)).reshape(-1,2));AT.append(t+nn);AG.append(np.full(len(q),grp));nn+=len(q)
back=V(0,0,1.)
z=-.452
while z<.205:
    hd=z<-.36;ln=np.interp(z,[-.45,-.36,-.25,0,.2],[.013,.021,.040,.052,.055]);w=ln*np.interp(z,[-.45,-.3,.2],[.40,.42,.46]);r=(bw(z)+bh(z))/2;m=max(6,int(2*np.pi*r/(w*1.35)));off=rng.random()
    for i in range(m):
        a=(i+off+rng.normal(0,.12))/m*2*np.pi;ea=abs((a+np.pi)%(2*np.pi)-np.pi);zz=z+rng.normal(0,ln*.10);u=np.array((zz+.470)/.72)
        if z<-.43 and (abs(ea-1.35)<.42 or ea>2.4 and z<-.445):continue
        p=body(u,np.array(a));e=.002;n=nrm(np.cross(body(u+e,np.array(a))-p,body(u,np.array(a+.01))-p));n=n if n@(p-V(0,bc(zz),zz))>0 else -n
        tuft(p-n*.0008,n,back+rng.normal(0,.05,3),ln*rng.uniform(.9,1.15),w,ln*rng.uniform(.05,.13)*(1.5 if .8<ea<2.2 and z>-.2 else 1),'h' if hd else 'c' if ea<1.5 else 'b',0,ln>.03)
    z+=ln*.46
Br=bones(rest);JD=Br[1]
for si in(1,-1):
    grp=NM.index('sheet%d'%si)
    for top in(1,0):
        for row in range(8 if top else 6):
            x=np.interp(row,[0,(8 if top else 6)-1],[.74,.03]);ln=np.interp(x,[0,.3,.74],[.028,.046,.092 if top else .080]);w=ln*np.interp(x,[0,.74],[.42,.215]);m=int(.66/(w*1.45))
            for i in range(m):
                u=(i+.5*(row%2)+rng.normal(0,.1))/m*.98+.01;u=np.clip(u,.005,.995);v=(.5-x/2) if top else (.5+x/2);F=lambda u,v:sheet(rest,Br,np.array([u]),np.array([v]))[0];p=F(u,v);du=F(min(u+.01,1),v)-F(max(u-.01,0),v);dv=F(u,v-.01 if top else v+.01)-p;n=nrm(np.cross(du,dv));n=n if (n[1]>0)==bool(top) else -n
                tuft((p-n*.0006)*[si,1,1],n*[si,1,1],nrm(dv+rng.normal(0,.0004,3))*[si,1,1],ln*rng.uniform(.92,1.1),w,ln*rng.uniform(.03,.09),'c' if top else 'b',grp,x>.5)
    for k in range(60):                                                     # trousers
        u=rng.uniform(.22,.72);a=rng.uniform(0,2*np.pi);f=lambda u,a:leg(rest,si,0,np.array([max(u-.02,0),u,min(u+.02,1)]),np.array([[a]]))[:,0];q=f(u,a);c=(f(u,a)[1]+f(u,a+np.pi)[1])/2;tuft(q[1],nrm(q[1]-c),nrm(q[2]-q[0]),.036,.0125,.004,'b',NM.index('leg%d_0'%si))
# eyes
E0=nn
for si in(1,-1):
    o=body(np.array((-.434+.470)/.72),np.array(si*1.36));d=nrm(V(si*.93,.10,-.36));e1=nrm(np.cross(d,up));e2=np.cross(e1,d);u=np.linspace(0,1.7,10)[:,None,None];a=np.linspace(0,2*np.pi,17)[None,:,None];q=np.cos(u)*d+np.sin(u)*(np.cos(a)*e1+np.sin(a)*e2);A.append((o-d*.0040+q*.0100).reshape(-1,3));AN.append(q.reshape(-1,3));AU.append(np.full((170,2),.9995));t=tri(10,17,0,False);A_=A[-1];nq=normals(A_,t);t=t if (nq*AN[-1]).sum()>0 else t[:,::-1];AT.append(t+nn);AG.append(np.full(170,0));nn+=170
SD=np.concatenate([np.full(len(a),i-1) for i,a in enumerate(A)]);H,HN,HU,TH,GV=np.vstack(A),np.vstack(AN),np.vstack(AU),np.vstack(AT),np.concatenate(AG);eye=(np.arange(len(H))>=E0)*1.
oi,ob,op,z_,w_,er=bind2(H,HN,P0,N0,T,GV,G,SD);print({NM[g]:round(er[GV==g].max(),3) for g in np.unique(GV) if er[GV==g].max()>.01});print('hawk hero',len(TH),'light',len(T),len(P0),'bind',er.max(),np.percentile(er,99.5),'span',H[:,0].max())
# --- atlas
W=2048;im=np.zeros((W,W,3));cav=np.ones((W,W));hm=np.zeros((W,W));nzz=lambda s,sh=(W,W):(lambda a:a/a.std())(nd.gaussian_filter(rng.normal(size=sh),s,mode='wrap'));n1=nzz((1.2,7));n2=nzz(16);n3=nzz(3)
def cell(k):x,y,w,h=CELL[k];u,v=np.meshgrid((np.arange(w)-3)/(w-6),(np.arange(h)-3)/(h-6));return (slice(y,y+h),slice(x,x+w)),np.clip(u,0,1),np.clip(v,0,1)
dark=V(.105,.078,.062);warm=V(.235,.150,.095);buff=V(.52,.40,.28);grey=V(.30,.275,.25)
for k in 'pstcbh':
    sl,u,v=cell(k);s=v*2-1;a=np.abs(s);n=n1[sl];m=n2[sl]
    br={'p':34,'s':30,'t':30,'c':16,'b':14,'h':12}[k];ph=(u*br*1.6-a*5.5)*2*np.pi;bb=np.sin(ph*(3 if k in'pst' else 2.2)+n*.8);hm[sl]=bb*.35+1.6*np.exp(-(s/.045)**2)*(1-u*.7)-a*.3
    c=lerp(dark,warm,np.clip(.28+.16*m,0,1)[...,None])*(1+.07*n+.10*bb)[...,None]
    if k in'ps':ba=np.sin((u*(9 if k=='p' else 8)+.16*a+.05*m)*2*np.pi);pale=np.clip(ba*1.6,0,1)*np.clip((s<0)*(.95-u)*1.7,0,1)*np.clip(a*4,0,1);c=lerp(c,grey*(1+.08*n[...,None]),(.62*pale)[...,None])
    if k=='t':ba=np.sin((u*10+.10*a)*2*np.pi);c=lerp(grey*(1+.08*n[...,None])*1.05,dark,np.clip(.5+ba*1.7,0,1)[...,None]);c=lerp(c,dark,(np.clip((u-.86)/.03,0,1)*np.clip((.975-u)/.01,0,1))[...,None])
    if k in'cbh':ed=np.clip((np.hypot(np.clip(u-.35,0,1)/.65,a*.92)-.80)/.14,0,1);c=lerp(c,{'c':warm*1.35,'b':buff*.80,'h':warm*1.1}[k],(ed*{'c':.62,'b':.60,'h':.45}[k])[...,None]);c=c*lerp(.55,1.08,np.clip(u*2.2,0,1))[...,None]
    c=lerp(c,V(.36,.30,.23),(.75*np.exp(-(s/.030)**2)*(1-u))[...,None] if k in'pst' else (.30*np.exp(-(s/.05)**2)*(1-u))[...,None]);im[sl]=c
def scaly(sl,u,v,nu,nv,c0,c1,pal):                                          # feathers painted flat, for the light mesh and between the real ones
    r=np.floor(u*nu);best=np.zeros(u.shape);c=np.zeros(u.shape+(3,))
    f=(u*nu)%1;g=((v*nv+.5*(r%2))%1-.5)*2;ed=np.clip((np.hypot(f,g*.8)-.72)/.2,0,1);hm[sl]=(1-ed)*1.2;m=n2[sl];n=n1[sl];c=lerp(c0,c1,np.clip(.35+.2*m,0,1)[...,None])*(1+.08*n)[...,None];c=lerp(c,pal,(ed*.45)[...,None])*(.75+.35*f)[...,None];im[sl]=c
sl,u,v=cell('body');ua=np.abs(v-.5)*2;scaly(sl,u,v,26,34,dark,warm,warm*1.3);w=np.clip((ua-.52)/.2,0,1)[...,None];im[sl]=lerp(im[sl],im[sl]*1.25+buff*.06,w)
zc=np.abs(np.clip(u/.02,0,1));sl2,u,v=cell('sheet');scaly(sl2,1-np.abs(2*v-1)*0-np.abs(v-.5)*0+0*u,u,1,30,dark,warm,warm*1.3);x=np.abs(2*v-1);scaly(sl2,x,u,8,30,dark,warm,warm*1.25)
sl,u,v=cell('leg');scaly(sl,u,v,8,9,warm*.8,warm*1.3,buff*.8)
sl,u,v=cell('toe');yel=V(.70,.50,.13);tal=np.clip((u-.655)/.012,0,1)[...,None];sc=np.abs(np.sin(u*46*np.pi));sd=np.abs(np.sin(v*7*np.pi));im[sl]=lerp(yel*(.62+.38*np.minimum(sc,sd)**.4+.05*n3[sl])[...,None],V(.030,.028,.030)*(1+.2*n1[sl])[...,None],tal);hm[sl]=np.minimum(sc,sd)**.5*1.5*(1-tal[...,0])
sl,u,v=cell('beak');cer=np.clip((.40-u)/.03,0,1)[...,None];im[sl]=lerp(lerp(V(.20,.21,.24),V(.025,.026,.032),np.clip((u-.4)/.25,0,1)[...,None])*(1+.10*n1[sl])[...,None],yel*(1+.06*n3[sl])[...,None],cer);nos=np.exp(-((u-.20)/.045)**2-((np.abs(v-.5)-.20)/.030)**2);im[sl]*=(1-.92*nos)[...,None]
sl,u,v=cell('low');im[sl]=lerp(yel*.95,V(.06,.06,.07),np.clip((u-.35)/.3,0,1)[...,None]);im[-3:,-3:]=.05
gx=np.gradient(nd.gaussian_filter(hm,.7),axis=1);gy=np.gradient(nd.gaussian_filter(hm,.7),axis=0);q=nrm(np.stack([-gx*1.5,gy*1.5,np.ones_like(gx)],-1))
bd=np.zeros((W,W),bool)
save(out,pos=np.stack(fr),nrm=np.stack(fn),hv=H,hn=HN,huv=HU,hi=TH,hc=np.c_[eye,eye*0,eye*0,eye*0+1],hc0=np.c_[oi,op],hc1=np.c_[ob[:,:2],z_,w_])
LU=np.vstack([x[4].reshape(-1,2) for x in L]);LU[T].astype('<f4').tofile(out+'/muv');T.ravel().astype('<f4').tofile(out+'/mid')
# lighter versions reuse the light mesh's own points, so they share its animation
def thin(fs,bs,skip):
    o=[];b=0
    for n_,u,v,_,_,fl,fe in L:
        nr,nc=u.shape;st=(fs if fe else bs);ri=np.unique(np.r_[np.arange(0,nr,st[0]),nr-1]);ci=np.unique(np.r_[np.arange(0,nc,st[1]),nc-1])
        if not any(n_.startswith(k) for k in skip):
            for a,a2 in zip(ri,ri[1:]):
                for c,c2 in zip(ci,ci[1:]):p=[b+a*nc+c,b+a*nc+c2,b+a2*nc+c,b+a2*nc+c2];q_=[[p[0],p[1],p[2]],[p[1],p[3],p[2]]];o+=[x[::-1] for x in q_] if fl else q_
        b+=nr*nc
    return np.array(o)
Tf=thin((2,2),(3,3),['leg1_2','leg1_3','leg1_4','leg1_5','leg-1_2','leg-1_3','leg-1_4','leg-1_5']);Tg=thin((4,2),(5,4),['leg','beak1','f1_10','f1_12','f1_14','f1_16','f-1_10','f-1_12','f-1_14','f-1_16'])
Tf.ravel().astype('<f4').tofile(out+'/lid');LU[Tf].astype('<f4').tofile(out+'/luv');Tg.ravel().astype('<f4').tofile(out+'/gid');LU[Tg].astype('<f4').tofile(out+'/guv');jpg(out+'/albedo.jpg',im);jpg(out+'/normal.jpg',q*.5+.5);print('lod',len(Tf),'far',len(Tg))
hd=TH[H[TH][:,:,2].mean(1)<-.33];tx=np.clip(im*1.9,0,1);F2=FRONT
def lv(k,R):t,b=dense(fr[k],T,250000);q=(fr[k][T[t]]*b[...,None]).sum(1);n=nrm((fn[k][T[t]]*b[...,None]).sum(1));n=n*np.sign((n@R.T)[:,2:3]);u=(LU[T[t]]*b[...,None]).sum(1);return show(q,n,tx[(u[:,1]*2047).astype(int),(u[:,0]*2047).astype(int)],R,(533,300))
BOT=np.array([[1.,0,0],[0,0,-1],[0,-1,0]])
Image.fromarray(np.vstack([np.hstack([view(H,TH,HU,tx,TOP@np.array([[0,0,1],[0,1,0],[-1,0,0.]])),view(H,TH,HU,tx,QUART)]),np.hstack([view(H,hd,HU,tx,SIDE),view(H,hd,HU,tx,QUART)]),np.pad(np.hstack([lv(k,R) for k,R in((4,F2),(8,F2),(12,F2))]),((0,0),(0,1),(0,0))),np.pad(np.hstack([lv(k,R) for k,R in((18,TOP),(19,QUART),(24,SIDE))]),((0,0),(0,1),(0,0)))])[:,:1599]).save(out+'/view.jpg')
