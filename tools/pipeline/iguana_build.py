# Step 3: rebuild the animal on a straight rig, animate it, and write mesh, atlas and animation.
import numpy as np
from PIL import Image
from scipy import ndimage as nd
B=np.load('ig/m_body.npz');r=B['r'].astype(float);col=B['col'].astype(float);bad=B['bad'];NS,NT=r.shape;SMAX=262.;UN=345.
rng=np.random.default_rng(5)
# --- tidy the body maps -------------------------------------------------
th=np.arange(NT)/NT*2*np.pi;sa=np.arange(NS)/(NS-1)*SMAX;ang=np.abs((th+np.pi)%(2*np.pi)-np.pi)          # 0 at the spine, pi under the belly
wrap=['nearest','wrap'];G=lambda a,s:nd.gaussian_filter(a,s if np.ndim(s) else (s,s),mode=wrap+['nearest']*(np.ndim(a)-2))
# where a leg leaves the body the scan has a stub or a hole: flatten those
def blob(s,a,ds,da):return np.exp(-(((sa[:,None]-s)/ds)**2+((ang[None]-a)/da)**2)**2)
flat=np.clip(np.maximum(blob(70,1.75,15,.62),blob(148,1.8,17,.75)),0,1);under=np.clip((ang[None]-2.0)/.5,0,1)*np.clip((sa[:,None]-82)/14,0,1)*np.clip((272-sa[:,None])/10,0,1);flat=np.maximum(flat,under*.9)
m=nd.gaussian_filter(np.pad(np.minimum(r,np.interp(sa,[0,20,45,60,90,120,150,170,262],[30,30,30,14,15.5,15.5,13.5,12,9])[:,None]),((0,0),(NT//2,NT//2)),mode='wrap'),(34,60))[:,NT//2:-NT//2]
r=r*(1-flat)+m*flat
r=np.minimum(r,np.interp(sa,[0,8,50,60,80,110,150,170,262],[99,99,99,17,17,17,15,13,9])[:,None])
# no pits deeper than a fold, and the plumper build of a hatchling
for _ in range(2):r=np.maximum(r,G(r,9)-.9)
r=r*np.interp(sa,[0,50,72,100,140,165,200,262],[1,1.04,1.16,1.24,1.20,1.10,1.04,1])[:,None]
# skin for the parts the log hid: detail from the flank, mirrored under
src=lambda off:np.roll(col,off,1)
lo=G(col,(26,26,0));dt=col-lo;pat=dt[:,(np.arange(NT)*1)%NT];d2=np.roll(dt[:,::-1],int(NT*.36),1);d3=np.roll(dt,int(NT*.5),1)
hole=np.clip(np.maximum(G(bad.astype(float),6)*1.7,flat),0,1)[...,None]
base=lo*(1-hole)+(G(col,(60,90,0))*.55+np.array([168,142,104.])*.45)*hole;col=base+dt*(1-hole)+d3*.8*hole
hs=r-G(r,10);h3=np.roll(hs,NT//2,1);r=r+h3*hole[...,0]*.8
# the scan has little hue noise worth keeping in the holes; take the yellow varnish out
L=col@[.3,.59,.11];col=L[...,None]*(1+.62*(col/(L[...,None]+1)-1))
col=col*(150/ (G(L,(120,160))[...,None]+1))**.55
col=np.clip(128+(col-128)*1.18,8,250)
# --- anatomy, in body lengths; nose at -z ------------------------------
Z0=-.47;TA=165.;TK=.85;EXT=112.                                     # tail beyond the vent is a little shorter than life
def z_of(s):s=np.asarray(s,float);return Z0+(np.minimum(s,TA)+np.maximum(s-TA,0)*TK)/UN
STOT=SMAX+EXT
def rad(s,t):                                                      # radius in units at arc s, angle t
    s=np.asarray(s,float);t=np.asarray(t,float);e=s>SMAX-6;q=np.where(e,(SMAX-6)-np.abs(((s-(SMAX-6))%80)-40)+0-0,s);q=np.where(e,SMAX-6-40+np.abs(((s-(SMAX-6))%80)-40),s)
    v=nd.map_coordinates(rw,[q/SMAX*(NS-1),(t/(2*np.pi)*NT)%NT],order=1,mode='grid-wrap')
    k=np.where(e,np.clip(1-(s-(SMAX-6))/(EXT+6),0,1)**.85,1.);mean=np.interp(q,sa,r.mean(1));tail=mean[...]*0+np.interp(SMAX-6,sa,r.mean(1))
    return np.where(e,tail*k+(v-mean)*k,v)/UN
rw=np.pad(r,((0,0),(0,0)))
nose=np.clip(sa/5,0,1)**.5;rw=r*nose[:,None]
def u_of(s):s=np.asarray(s,float);e=s>SMAX-6;return np.where(e,SMAX-6-40+np.abs(((s-(SMAX-6))%80)-40),s)/SMAX
HIP=(148.,.026,-.004);SHO=(70.,.030,-.012)
LEG={'h':dict(at=HIP,l=(.088,.090),R=[(0,.026),(.15,.032),(.30,.031),(.42,.024),(.52,.0175),(.62,.0195),(.74,.0165),(.88,.0105),(1,.0088)],toes=[(.018,-42),(.034,-22),(.050,-8),(.060,8),(.034,46)],pad=(.040,.0100),yaw=24),
     'f':dict(at=SHO,l=(.064,.062),R=[(0,.018),(.2,.0225),(.36,.0195),(.5,.0140),(.62,.0165),(.76,.0130),(.90,.0088),(1,.0078)],toes=[(.017,-52),(.026,-24),(.031,0),(.029,24),(.019,52)],pad=(.016,.0085),yaw=16)}
# --- poses --------------------------------------------------------------
def nrm(v):return v/(np.linalg.norm(v,axis=-1,keepdims=True)+1e-12)
def spine(clip,k):
    s=np.linspace(0,STOT,260);z=z_of(s);y=np.interp(s,[0,20,45,70,110,150,190,262,STOT],[.118,.120,.108,.090,.080,.080,.068,.036,.012]);x=np.zeros_like(s);hy=0
    zs,zh=z_of(SHO[0]),z_of(HIP[0])
    if clip=='run':
        p=2*np.pi*k;x=.030*np.cos(p)*np.cos(np.pi*np.clip((z-zs)/(zh-zs),-.6,1.5));x*=np.clip((s-10)/50,.15,1);y=y+.013*np.sin(2*p+.6)*np.clip((210-s)/60,0,1)+.030*np.clip((s-165)/80,0,1)*(1+.3*np.sin(2*p));y=y+.004*np.sin(2*p)*(s<40)
    elif clip=='idle':
        p=2*np.pi*k;y=y-.022*np.clip((s-55)/20,0,1)*np.clip((230-s)/60,0,1)+.010*np.clip((60-s)/50,0,1)*np.sin(p);x=.03*np.clip((s-190)/150,0,1)*np.sin(p+1)+.10*np.clip((s-190)/185,0,1)**2
    elif clip=='held':                                              # ribs still, everything else fighting: grips are fitted to this trunk
        p=2*np.pi*k;x=.085*np.sin(p-(z-Z0)*7)*np.clip((s-172)/110,0,1)+.034*np.sin(2*p)*np.clip((38-s)/38,0,1)**1.3;y=y+.050*np.sin(p*2-z*5)*np.clip((s-172)/120,0,1)+.030*np.clip((38-s)/38,0,1)*(.6+.7*np.sin(p))
    else:
        p=2*np.pi*k;x=.055*np.sin(p-(z-Z0)*9)*np.clip((s+40)/170,0,1);y=y+.012*np.sin(2*p+z*8)+.020*np.clip((60-s)/50,0,1)*np.sin(p*2)
    c=np.stack([x,y,z],1);return s,c
def frame_at(s,sg,c):
    p=np.stack([np.interp(s,sg,c[:,k]) for k in range(3)],-1);g=np.gradient(c,sg,axis=0);t=nrm(np.stack([np.interp(s,sg,g[:,k]) for k in range(3)],-1))
    side=nrm(np.cross(t,np.broadcast_to([0,1.,0],t.shape)));return p,t,side,np.cross(side,t)
def foot_target(which,sgn,clip,k,hip):
    L=LEG[which];front=which=='f';w=.108 if not front else .088
    ph=(k+(0 if (sgn>0)!=front else .5))%1;pitch=0.;curl=0.
    if clip=='run':
        D=.17 if not front else .14;A=.100 if not front else .082;ctr=.010 if not front else -.030
        if ph<D:u=ph/D;z=ctr-A+2*A*u;y=.0125;pitch=-.75*np.clip((u-.72)/.28,0,1);y+=.020*np.clip((u-.72)/.28,0,1)*(1 if not front else .5)
        else:
            u=(ph-D)/(1-D);e=u*u*(3-2*u);z=ctr+A-2*A*e;y=.0125+(.062 if not front else .042)*np.sin(np.pi*np.clip(u,0,1))**.8;pitch=-.75*(1-np.clip(u/.45,0,1))+.35*np.sin(np.pi*np.clip((u-.4)/.6,0,1));curl=np.sin(np.pi*u);y+=.020*(1-np.clip(u/.25,0,1))*(1 if not front else .5);w=w-.012*np.sin(np.pi*u)
    elif clip=='idle':z=(-.030 if not front else -.034)+(.012*sgn);y=.0125
    elif clip=='held':
        q=2*np.pi*(k*2)+(0 if front else 2.1)+(1.7 if sgn>0 else 0);z=(-.070 if front else .088)+.034*np.sin(q);y=.030+.036*np.cos(q);w=w*(1.0+.10*np.sin(q));pitch=.6*np.sin(q);curl=.8
    else:
        q=2*np.pi*(k*2)+ (0 if front else 2.1)+(1.7 if sgn>0 else 0);z=.055*np.sin(q);y=.045+.035*np.cos(q);w=w*(1.02+.12*np.sin(q*.5*2));pitch=.6*np.sin(q);curl=.6
    return np.array([sgn*w+hip[0]*.4,y,hip[2]+z]),pitch,curl
def leg_pose(which,sgn,clip,k,sg,c):
    L=LEG[which];s,ox,oy=L['at'];p,t,side,up=frame_at(np.array([s]),sg,c);p,t,side,up=p[0],t[0],side[0],up[0];hip=p-side*sgn*ox+up*oy
    root=p-side*sgn*ox*.35+up*(oy+.004);tgt,pitch,curl=foot_target(which,sgn,clip,k,hip);l1,l2=L['l'];v=tgt-hip;d=np.linalg.norm(v);dm=(l1+l2)*.985
    if d>dm:tgt=hip+v/d*dm;d=dm
    a=(l1*l1-l2*l2+d*d)/(2*d);h=np.sqrt(max(l1*l1-a*a,1e-8));ax=nrm(tgt-hip);pole=np.array([sgn*.95,.50,(-.80 if which=='h' else .85) if clip!='held' else (.35 if which=='h' else -.35)]);pole=nrm(pole-ax*(pole@ax));kn=hip+ax*a+pole*h
    return root,hip,kn,tgt,pitch,curl,t
def limb_curve(root,hip,kn,an,n):
    P=[root,hip,kn,an];u=np.linspace(0,1,n)
    # quarter circle-ish corner at the knee
    a=kn+(hip-kn)*.30;b=kn+(an-kn)*.30;q=np.linspace(0,1,9)[:,None];cor=(1-q)**2*a+2*q*(1-q)*(kn*.8+(a+b)*.1)+q*q*b;pts=np.vstack([root[None],hip[None]*.6+a*.4*0+hip*.4,cor,an[None]])
    s=np.r_[0,np.cumsum(np.linalg.norm(np.diff(pts,axis=0),axis=1))];s0=np.r_[s[0],s[1],np.linspace(s[2],s[10],9),s[11]];s=s0/s0[-1];c=np.stack([np.interp(u,s,pts[:,k]) for k in range(3)],1);return c
def tube_frames(c,ref):
    t=nrm(np.gradient(c,axis=0));side=nrm(np.cross(t,np.broadcast_to(ref,t.shape)));return t,side,np.cross(side,t)
# --- assembly: evaluate every vertex for one pose ------------------------
class Part:pass
def grid(nr,nt,b,close=True):
    i=np.arange(nr-1)[:,None]*(nt+1)+np.arange(nt)[None];i=i.ravel()+b;return np.vstack([np.c_[i,i+nt+1,i+1],np.c_[i+1,i+nt+1,i+nt+2]])
SP=[];q=17.
while q<250:
    SP.append(q);q+=3.0 if q<60 else 3.7 if q<150 else 4.4
spH=np.interp(SP,[17,30,48,75,110,150,190,250],[.006,.017,.024,.017,.0145,.013,.010,.004])*rng.uniform(.82,1.15,len(SP));spL=rng.normal(0,.10,len(SP))
def build(level):
    """level 0 light, 1 hero. Returns eval(clip,k)->positions, uv, tris, eye, and body/limb grid info"""
    F=level==1;V=[];uv=[];tri=[];eye=[];info=[];n=0
    sr=np.r_[np.linspace(0,1,1)*0,np.cumsum(np.interp(np.linspace(0,1,(232 if F else 58)),[0,.05,.22,.4,.65,1],[.35,.8,.9,1.15,1.1,1.5]))];sr=sr/sr[-1]*STOT;nt=76 if F else 19
    ts=np.linspace(0,1,nt+1)*2*np.pi+np.pi                         # seam under the belly
    S_,T_=np.meshgrid(sr,ts,indexing='ij');Rb=rad(S_,T_)
    parts=[('body',S_,T_,Rb)];uv.append(np.c_[(u_of(S_).ravel()*2040+4)/2048,((T_-np.pi)/(2*np.pi)*1184+6).ravel()/2048]);tri.append(grid(len(sr),nt,n));eye.append(np.zeros(S_.size));info.append(('body',n,len(sr),nt));n+=S_.size
    for w in 'hf':
        for sg in(1,-1):
            nr,na=(40,22) if F else (11,8);u=np.linspace(0,1,nr);a=np.linspace(0,1,na+1)*2*np.pi;R_=np.interp(u,*zip(*LEG[w]['R']))[:,None]*(1+.10*np.cos(2*a)[None])
            if F:
                rr=((np.arange(na+1)/na*330).astype(int)+ (512-165))%NT;ss=(520+u*430).astype(int);R_=R_+(hsm[ss][:,rr]/UN*.9)*(np.minimum(1,8*np.minimum(np.arange(na+1),na-np.arange(na+1))/na))[None]
            parts.append(('limb',w,sg,u,a,R_));v=np.abs(np.linspace(-1,1,na+1));U_=np.repeat(u[:,None],na+1,1)*(.46 if w=='h' else .34)+(.02 if w=='h' else .52)
            uv.append(np.c_[U_.ravel(),(1222+np.repeat(v[None],nr,0).ravel()*380)/2048]);tri.append(grid(nr,na,n));eye.append(np.zeros(nr*(na+1)));info.append(('limb',n,nr,na));n+=nr*(na+1)
            for ti,(ln,an) in enumerate([(0,0)]+LEG[w]['toes']):
                nr,na=(9,8) if F else (5,5);nr=nr if ti else (7 if F else 4)
                parts.append(('toe',w,sg,ti,ln,an,nr,na));uu=np.linspace(0,1,nr);U_=np.repeat(uu[:,None],na+1,1);vv=np.repeat(np.abs(np.linspace(-1,1,na+1))[None],nr,0)
                uv.append(np.c_[(300+U_.ravel()*(700 if ti else 300))/2048,(1624+vv.ravel()*180)/2048]);tri.append(grid(nr,na,n));eye.append(np.zeros(nr*(na+1)));info.append(('toe',n,nr,na));n+=nr*(na+1)
    for j,s in enumerate(SP):
        if not F and j%2:continue
        nr,na=(5,6) if F else (3,4);parts.append(('spine',s,spH[j]*(1 if F else 1.15),spL[j],nr,na,1. if F else 1.7));uu=np.repeat(np.linspace(0,1,nr)[:,None],na+1,1);vv=np.repeat(np.linspace(0,1,na+1)[None],nr,0)
        uv.append(np.c_[(20+vv.ravel()*200)/2048,(1634+uu.ravel()*380)/2048]);tri.append(grid(nr,na,n));eye.append(np.zeros(nr*(na+1)));info.append(('spine',n,nr,na));n+=nr*(na+1)
    for sg,(es,et) in EYES.items():
        nr,na=(12,16) if F else (6,9);parts.append(('eye',es,et,nr,na));uv.append(np.tile([[.4,.95]],(nr*(na+1),1)));tri.append(grid(nr,na,n));eye.append(np.ones(nr*(na+1)));info.append(('eye',n,nr,na));n+=nr*(na+1)
    def ev(clip,k):
        sg,c=spine(clip,k);out=[];lp={}
        for p in parts:
            if p[0]=='body':
                _,S_,T_,R_=p;q,t,side,up=frame_at(S_[:,0],sg,c);out.append((q[:,None]+R_[...,None]*(np.cos(T_)[...,None]*up[:,None]+np.sin(T_)[...,None]*side[:,None])).reshape(-1,3))
            elif p[0]=='limb':
                _,w,s,u,a,R_=p;L=leg_pose(w,s,clip,k,sg,c);lp[w,s]=L;cc=limb_curve(*L[:4],len(u));ref=nrm(np.cross(L[2]-L[1],L[3]-L[2]))*s;t,side,up=tube_frames(cc,ref)
                out.append((cc[:,None]+R_[...,None]*(np.cos(a)[None,:,None]*up[:,None]+np.sin(a)[None,:,None]*side[:,None])).reshape(-1,3))
            elif p[0]=='toe':
                _,w,s,ti,ln,an,nr,na=p;L=lp[w,s];ank=L[3];pitch,curl=L[4],L[5];fw=nrm(np.array([-L[6][0],0,-L[6][2]]));yaw=np.radians(LEG[w]['yaw'])*s;pl,pr=LEG[w]['pad']
                rot=lambda v,a:np.array([v[0]*np.cos(a)-v[2]*np.sin(a),v[1],v[0]*np.sin(a)+v[2]*np.cos(a)]);f=rot(fw,yaw);upv=np.array([0,1.,0]);f3=f*np.cos(pitch)+upv*np.sin(pitch);u3=upv*np.cos(pitch)-f*np.sin(pitch)
                uu=np.linspace(0,1,nr);a=np.linspace(0,1,na+1)*2*np.pi
                if ti==0:cc=ank+f3*(uu[:,None]*pl*1.12-.004)+u3*(-.0035*uu)[:,None];rr=pr*np.interp(uu,[0,.3,.8,1],[.80,.95,1.05,.35]);fl=np.interp(uu,[0,1],[.85,.55]);ww=np.interp(uu,[0,1],[1,1.35 if w=='h' else 1.55]);sd=np.cross(f3,u3)
                else:
                    g=rot(f,np.radians(an)*s);g3=g*np.cos(pitch-curl*.5)+upv*np.sin(pitch-curl*.5);u3b=upv*np.cos(pitch-curl*.5)-g*np.sin(pitch-curl*.5);sd=np.cross(g3,u3b);st=ank+f3*pl*(.80 if an<40 else .25 if w=='h' else .7)-u3*.004+sd*np.sin(np.radians(an)*s)*-pr*.0
                    arch=np.interp(uu,[0,.35,.7,.86,1],[0,.0045,.0005,.0022,-.0050]);cc=st+g3*(uu*ln*1.30)[:,None]+u3b*(arch-.0015*uu)[:,None];b=.0056 if w=='h' else .0052;rr=b*np.interp(uu,[0,.3,.55,.78,.84,1],[1.15,1.0,.92,.78,.55,.05]);fl=np.full(nr,.95);ww=np.ones(nr);u3=u3b
                out.append((cc[:,None]+(rr*fl)[:,None,None]*np.cos(a)[None,:,None]*u3+(rr*ww)[:,None,None]*np.sin(a)[None,:,None]*sd).reshape(-1,3))
            elif p[0]=='spine':
                _,s,h,le,nr,na,fat=p;q,t,side,up=[x[0] for x in frame_at(np.array([s]),sg,c)];uu=np.linspace(0,1,nr);a=np.linspace(0,1,na+1)*2*np.pi;r0=rad(np.array([s]),np.array([0.]))[0];cc=q+up*(r0-.0025+uu*h)[:,None]+t*(h*(.25*uu+.45*uu*uu))[:,None]+side*(le*h*uu)[:,None];k_=(1-uu)**.75+.02
                out.append((cc[:,None]+(k_*.0021*fat)[:,None,None]*np.cos(a)[None,:,None]*side+(k_*.0062*fat**.5*(.6+h/.03))[:,None,None]*np.sin(a)[None,:,None]*t).reshape(-1,3))
            else:
                _,es,et,nr,na=p;q,t,side,up=[x[0] for x in frame_at(np.array([es]),sg,c)];d=np.cos(et)*up+np.sin(et)*side;r0=EYR[et];o=q+d*(r0-.0034);b=nrm(np.cross(d,t));ph=np.linspace(0,np.pi*.62,nr);a=np.linspace(0,1,na+1)*2*np.pi
                out.append((o+.0083*(np.cos(ph)[:,None,None]*d+np.sin(ph)[:,None,None]*(np.cos(a)[None,:,None]*t*1.08+np.sin(a)[None,:,None]*b*.9))).reshape(-1,3))
        out=np.vstack(out)
        if clip not in('hurt','held'):out[:,1]=np.maximum(out[:,1],.0015)
        return out
    return ev,np.vstack(uv),np.vstack(tri).astype('<i4'),np.concatenate(eye),info
hsm=G(r-G(r,14),2.0)
EYES={1:(12.9,145/1024*2*np.pi),-1:(12.9,833/1024*2*np.pi)}
EYR={et:np.median(r[int(es/SMAX*NS)-22:int(es/SMAX*NS)+22:4,int(et/2/np.pi*NT)-22:int(et/2/np.pi*NT)+22:4])/UN for es,et in EYES.values()}
def normals(P,T):
    n=np.cross(P[T[:,1]]-P[T[:,0]],P[T[:,2]]-P[T[:,0]]);N=np.zeros_like(P)
    for k in range(3):np.add.at(N,T[:,k],n)
    N=N[W] if False else N;g=np.zeros((gid.max()+1,3));np.add.at(g,gid,N);return nrm(g[gid])
if __name__=='__main__':
    ev,uv,T,eye,info=build(0);P0=ev('idle',0);gid=np.unique(P0.round(6),axis=0,return_inverse=True)[1].ravel();n=normals(P0,T)
    c=P0-np.array([0,.08,0])*(1);b=info[0];mid=(b[2]//2)*(b[3]+1);qq=slice(mid,mid+b[3]);print('outward',(n[qq]*(P0[qq]-P0[qq].mean(0))).sum(1).mean())
    flip=(n[qq]*(P0[qq]-P0[qq].mean(0))).sum(1).mean()<0
    if flip:T=T[:,[0,2,1]]
    F=[('run',k/24) for k in range(25)]+[('idle',k/10) for k in range(11)]+[('hurt',k/14) for k in range(15)]+[('held',k/14) for k in range(15)]
    zz=np.linspace(-.40,0,21);ph_=np.arange(24)/24*2*np.pi;np.savez('igo/trunk.npz',z=zz,R=rad(np.repeat(((zz-Z0)*UN)[:,None],24,1),np.repeat(ph_[None],21,0)),y=np.interp((zz-Z0)*UN,[0,20,45,70,110,150,190],[.118,.120,.108,.090,.080,.080,.068]))     # what a grip closes on: angle 0 at the spine
    X=[ev(*f) for f in F];Nn=[normals(x,T) for x in X];print('light',len(P0),len(T),'frames',len(X),'ground',min(x[:,1].min() for x in X[:36]),'z',P0[:,2].min(),P0[:,2].max())
    X=np.array(X);X.astype('<f4').tofile('igo/pos');np.array(Nn).astype('<f4').tofile('igo/nrm');uv.astype('<f4').tofile('igo/uv');T[:,[0,2,1]].astype('<i4').tofile('igo/idx');eye.astype('<f4').tofile('igo/eye')
    # hero, bound to the light mesh in the idle pose
    ev1,uv1,T1,eye1,info1=build(1);
    if flip:T1=T1[:,[0,2,1]]
    H=ev1('idle',0);I=np.zeros((len(H),3),int);W=np.zeros((len(H),3));nl=Nn[25];Pl=X[25]
    for a,b in zip([i for i in info if i[0]!='spine'],[i for i in info1 if i[0]!='spine']):
        k0,b0,r0,t0=a;k1,b1,r1,t1=b
        if k0=='body':
            f=lambda F_:np.r_[0,np.cumsum(np.interp(np.linspace(0,1,F_),[0,.05,.22,.4,.65,1],[.35,.8,.9,1.15,1.1,1.5]))];s0=f(58);s0/=s0[-1];s1=f(232);s1/=s1[-1];x=np.interp(s1,s0,np.arange(len(s0)))
        else:x=np.linspace(0,r0-1,r1)
        y=np.linspace(0,t0,t1+1);x,y=np.meshgrid(x,y,indexing='ij');x=x.ravel();y=y.ravel();i=np.minimum(x.astype(int),r0-2);j=np.minimum(y.astype(int),t0-1);fx=x-i;fy=y-j;s=slice(b1,b1+r1*(t1+1));A=b0+i*(t0+1)+j;w=t0+1
        lo_=fx+fy<=1;I[s]=np.where(lo_[:,None],np.c_[A,A+w,A+1],np.c_[A+w+1,A+1,A+w]);W[s]=np.where(lo_[:,None],np.c_[1-fx-fy,fx,fy],np.c_[fx+fy-1,1-fx,1-fy])
    # spines: hold on to the back's crest triangle, and carry the offset in the light spine nearest
    ls=[i for i in info if i[0]=='spine'];hs_=[i for i in info1 if i[0]=='spine']
    from scipy.spatial import cKDTree
    b=info[0];body=np.arange(b[1],b[1]+b[2]*(b[3]+1));tr=T[(T.max(1)<b[1]+b[2]*(b[3]+1))];ce=X[25][tr].mean(1);kt=cKDTree(ce)
    for _,b1,r1,t1 in hs_:
        s=np.arange(b1,b1+r1*(t1+1));foot=H[s].reshape(r1,t1+1,3)
        d,k=kt.query(H[s]);t=tr[k];a,bb,c_=Pl[t[:,0]],Pl[t[:,1]],Pl[t[:,2]];
        # solve point = bary point + disp*normal by a few fixed-point steps
        w=np.full((len(s),3),1/3.)
        for it in range(12):
            nn=nrm((nl[t]*w[...,None]).sum(1));fn=np.cross(bb-a,c_-a);fn=nrm(fn);h=((H[s]-a)*fn).sum(1)/np.maximum((nn*fn).sum(1),.3);q=H[s]-nn*h[:,None]
            v0,v1,v2=bb-a,c_-a,q-a;d00=(v0*v0).sum(1);d01=(v0*v1).sum(1);d11=(v1*v1).sum(1);d20=(v2*v0).sum(1);d21=(v2*v1).sum(1);de=d00*d11-d01*d01;vv=(d11*d20-d01*d21)/de;ww=(d00*d21-d01*d20)/de;w=np.c_[1-vv-ww,vv,ww]
        I[s]=t;W[s]=w
    bp=(Pl[I]*W[...,None]).sum(1);bn=nrm((nl[I]*W[...,None]).sum(1));D=((H-bp)*bn).sum(1);res=np.linalg.norm(H-bp-bn*D[:,None],axis=1);print('hero',len(H),len(T1),'residual mean/max',res.mean(),res.max(),'disp',D.min(),D.max())
    gid=np.unique(H.round(6),axis=0,return_inverse=True)[1].ravel();N1=normals(H,T1);
    H.astype('<f4').tofile('igo/hv');N1.astype('<f4').tofile('igo/hn');uv1.astype('<f4').tofile('igo/huv');T1[:,[0,2,1]].astype('<i4').tofile('igo/hi');np.c_[I,D].astype('<f4').tofile('igo/hc0');np.c_[W[:,:2],np.zeros((len(H),2))].astype('<f4').tofile('igo/hc1');np.c_[eye1,eye1*0,eye1*0,eye1*0+1].astype('<f4').tofile('igo/hc')
    # --- atlas
    A=np.zeros((2048,2048,3));Hh=np.zeros((2048,2048))
    rs=lambda a,h,w:np.asarray(Image.fromarray(np.clip(a,0,255).astype('u1')).resize((w,h),Image.LANCZOS)).astype(float)
    rf=lambda a,h,w:np.asarray(Image.fromarray(a.astype('f4')).resize((w,h),Image.BICUBIC)).astype(float)
    cb=np.roll(col,-NT//2,1).transpose(1,0,2);hb=np.roll(r,-NT//2,1).T;A[6:1190,4:2044]=rs(cb,1184,2040);Hh[6:1190,4:2044]=rf(hb,1184,2040)
    pc=np.roll(col,NT//2,1)[500:1010,NT//2-190:NT//2+190].transpose(1,0,2);ph=np.roll(r,NT//2,1)[500:1010,NT//2-190:NT//2+190].T;pc=np.hstack([pc,pc[:,::-1]]);ph=np.hstack([ph,ph[:,::-1]])
    A[1212:1612,:]=rs(pc,400,2048);Hh[1212:1612,:]=rf(ph,400,2048)
    # toes: tan skin with cross scutes, then a dark claw
    y,x=np.mgrid[0:200,0:760];sc=np.abs(((x/27+.15*np.sin(y/19))%1)-.5)*2;tc=np.array([150,128,98.])*(.72+.34*sc[...,None])+rng.normal(0,7,(200,760,1));cl=np.clip((x-560)/28,0,1)[...,None];tc=tc*(1-cl)+(np.array([46,38,31.])+30*np.clip((x-600)/140,0,1)[...,None])*cl;A[1614:1814,290:1050]=tc;Hh[1614:1814,290:1050]=sc**.5*.5*(1-cl[...,0])
    # spines: bone-dark base to pale tip
    y=np.linspace(0,1,400)[:,None,None];st=np.array([64,55,46.])*(1-y**1.3)+np.array([206,186,150.])*y**1.3;A[1624:2024,8:232]=st*(1+.10*nd.gaussian_filter(rng.normal(size=(400,224)),(30,1.5))[...,None]*8)
    hh=nd.gaussian_filter(Hh,.7);fine=hh-nd.gaussian_filter(Hh,9);cav=hh-nd.gaussian_filter(Hh,5);
    px=UN*0+1.;gx=np.gradient(fine,axis=1)*7.8;gy=np.gradient(fine,axis=0)*np.interp(np.arange(2048),[0,1190,1191,2047],[9,9,9,3])[:,None];edge=np.zeros((2048,2048));edge[8:1188,8:2040]=1;edge[1216:1608]=1;edge[1618:1810,296:1044]=1;gx*=edge;gy*=edge;l=np.sqrt(gx**2+gy**2+1)
    nm=np.dstack([.5-.5*gx/l,.5+.5*gy/l,.5+.5/l]);cv=np.clip(.5+cav*edge/ (np.std(cav[8:1188])*4.4),0,1)
    A=A*(1+.30*(cv[...,None]-.5));q=A.sum(2)<=1;ii=nd.distance_transform_edt(q,return_distances=False,return_indices=True);A=A[tuple(ii)]
    for nme,a in(('albedo',A/255),('normal',nm),('cavity',cv)):Image.fromarray((np.clip(a,0,1)*255).astype('u1')).save(f'igo/lizard_{nme}.jpg',quality=90)
