# Sculpts a Galapagos racer from scratch: plated head, hinged jaws with gums, teeth and tongue, whip tail.
# The body lies straight along z (nose -Z, length 1); the game bends it. COLOR: r jaw side (0 lower, .5 fixed, 1 upper), g part, b eye.
# usage: racer.py <out dir>
import sys;from meshkit import *
out=sys.argv[1];MID=.0200;HINGE=.0455                                  # jaw hinge, distance behind the nose
# half-width, height above and below the axis, by distance from the nose
S =[0,.0015,.004,.008,.014,.020,.026,.032,.038,.045,.054,.064,.08,.12,.2,.35,.5,.6,.7,.8,.9,.96,1]
Wd=[.0030,.0046,.0060,.0072,.0088,.0104,.0118,.0128,.0131,.0122,.0100,.0088,.0088,.0098,.0118,.0142,.0146,.0136,.0108,.0074,.0040,.0020,.0002]
Up=[.0012,.0030,.0042,.0056,.0076,.0090,.0095,.0095,.0092,.0087,.0080,.0078,.0082,.0096,.0118,.0142,.0146,.0136,.0108,.0074,.0040,.0020,.0002]
Dn=[.0010,.0028,.0036,.0042,.0050,.0056,.0060,.0064,.0068,.0070,.0070,.0072,.0078,.0092,.0112,.0134,.0138,.0130,.0104,.0072,.0040,.0020,.0002]
from scipy.interpolate import PchipInterpolator as PI
fw,fu,fd=PI(S,Wd),PI(S,Up),PI(S,Dn)
def surf(s,a):                                                         # a: angle from straight up
    c,sn=np.cos(a),np.sin(a);w,u,d=fw(s),fu(s),fd(s);hd=np.clip((.050-s)/.012,0,1);e=1-.20*hd                      # heads are boxier than bodies
    x=np.sign(sn)*np.abs(sn)**e*w;y=np.where(c>0,np.abs(c)**(1-.28*hd)*u,-np.abs(c)**(1-.25*hd)*d)
    ea=np.abs((a+np.pi)%(2*np.pi)-np.pi);hu=lambda s0,a0,ds,da:np.exp(-((s-s0)/ds)**2-((ea-a0)/da)**2)
    k=1+.13*hu(.0215,.88,.0050,.17)-.12*hu(.0215,1.22,.0036,.20)-.07*hu(.0120,1.30,.0060,.22)+.05*hu(.034,1.75,.009,.40)          # brow ridge, eye socket, cheek hollow, jaw muscle
    k=k-.35*hu(.0048,1.05,.0009,.13)-.04*hu(.012,0,.006,.35)
    # head plates: grooves between them, on the top of the head only
    ax=np.abs(x);top=np.clip((1.12-ea)/.12,0,1)*(s<.043);gr=0
    for l in[(.0075,.5),(.0125,.8),(.0165,1),(.0300,1),(.0410,1)]:gr=gr+np.exp(-((s-l[0]-.12*ax*(l[0]>.02))/.00042)**2)*l[1]
    gr=gr+np.exp(-(ax/.00040)**2)*((s>.0165)*(s<.0075)+(s>.030)+(s<.0125))+np.exp(-((ax-.0036-.02*(s-.0165))/.00042)**2)*(s>.0165)*(s<.030)
    lab=np.clip((ea-1.36)/.05,0,1)*np.clip((2.35-ea)/.1,0,1)*(s<HINGE);gr=gr*top+lab*np.exp(-(((s*1000/3.6)%1-.5)/.10)**2)*.8      # lip plates
    k=k-.020*np.clip(gr,0,1);return x*k,y*k
B=[];BN=[];BC=[];BI=[];n=0
def add(P,I,C,N=None):
    global n
    B.append(P);BC.append(np.broadcast_to(C,(len(P),4)));BI.append(np.asarray(I)+n);BN.append(N if N is not None else normals(P,np.asarray(I)));n+=len(P)
def strip(nr,nc,flip=False):
    i=(np.arange(nr-1)[:,None]*nc+np.arange(nc-1)).ravel();t=np.vstack([np.c_[i,i+1,i+nc],np.c_[i+1,i+nc+1,i+nc]]);return t[:,::-1] if flip else t
def make(head,neck,body,na,extras):
    global B,BN,BC,BI,n;B,BN,BC,BI,n=[],[],[],[],0
    lip=lambda s:np.full_like(s,1.88)                                                        # lip line, angle from the top
    sh=HINGE*np.linspace(0,1,head)**1.25;L=lip(sh)
    def shell(ss,a0,a1,m,side,bow=0):
        A=a0[:,None]+(a1-a0)[:,None]*np.linspace(0,1,m);Sg=np.repeat(ss[:,None],m,1);x,y=surf(Sg,A);return np.stack([x,y+MID,Sg-.5],-1).reshape(-1,3)
    m=int(na*L[0]/np.pi)//2*2+1;ml=na-m+2
    up=shell(sh,-L,L,m,1);lo=shell(sh,L,2*np.pi-L,ml,0)
    tu=strip(head,m,True);tl=strip(head,ml,True)
    def edge(p,m):return p.reshape(head,m,3)
    # gums: the mouth lining, an inward copy of each lip pulled up into the palate or down into the floor
    U,Lo=edge(up,m),edge(lo,ml);q=max(5,na//8)
    def lining(l,r,h,sgn):
        t=np.linspace(0,1,q)[None,:,None];p=l[:,None]*(1-t)+r[:,None]*t;in_=np.sin(np.pi*t);p=p+np.array([0,1,0])*sgn*in_**.6*(h[:,None,None]);p[...,0]*=.93;return p
    hu=np.minimum(fu(sh)*.42,.0040);hl=np.minimum(fd(sh)*.38,.0026);pu=lining(U[:,0],U[:,-1],hu,1);pl=lining(Lo[:,-1],Lo[:,0],hl,-1)
    add(up,tu,[1,0,0,1]);add(lo,tl,[0,0,0,1]);add(pu.reshape(-1,3),strip(head,q,False),[1,.5,0,1]);add(pl.reshape(-1,3),strip(head,q,True),[0,.5,0,1])
    # front caps
    for p,c,f in((np.vstack([U[0],pu[0,::-1]]),1,1),(np.vstack([Lo[0],pl[0,::-1]]),0,0)):
        ctr=p.mean(0)-[0,0,.0011];k=len(p);I=np.c_[np.arange(k),(np.arange(k)+1)%k,np.full(k,k)];add(np.vstack([p,ctr]),I if f else I,[c,0,0,1])
    # skin between the open jaws at the corner of the mouth, then the body
    sb=np.r_[HINGE+(np.linspace(0,1,neck)*(.12-HINGE)),np.linspace(.12,1,body)[1:]];a=np.r_[np.linspace(-L[-1],L[-1],m),np.linspace(L[-1],2*np.pi-L[-1],ml)[1:]];Sg=np.repeat(sb[:,None],len(a),1);x,y=surf(Sg,np.repeat(a[None],len(sb),0))
    add(np.stack([x,y+MID,Sg-.5],-1).reshape(-1,3),strip(len(sb),len(a),True),[.5,0,0,1])
    gl=np.linspace(0,2*np.pi,na//2+1);thr=np.stack([np.stack([np.cos(gl)*fw(HINGE)*r,MID+np.sin(gl)*fu(HINGE)*.75*r,np.full_like(gl,HINGE+z-.5)],1) for r,z in((.93,-.0012),(.60,.004),(.15,.012))]).reshape(-1,3);add(thr,strip(3,len(gl)),[.5,.75,0,1])
    # eyes
    for s in(1,-1):
        x,y=surf(np.array([.0215]),np.array([1.17*s]));o=np.array([x[0]*.80,y[0]*.93+MID,.0215-.5]);d=nrm(np.array([s*.93,.30,-.22]));e1=nrm(np.cross(d,[0,1,0]));e2=np.cross(e1,d);r=.0031;nu,nv=(12,20) if extras else (5,8)
        u=np.linspace(0,np.pi*.62,nu)[:,None,None];v=np.linspace(0,2*np.pi,nv)[None,:,None];q_=np.cos(u)*d+np.sin(u)*(np.cos(v)*e1+np.sin(v)*e2);c=np.zeros((nu*nv,4));c[:,0]=1;c[:,2]=1;c[:,1]=np.repeat(np.linspace(0,1,nu),nv);c[:,3]=1
        add((o+q_*r).reshape(-1,3),strip(nu,nv,True),c,q_.reshape(-1,3))
    if extras:
        for jaw in(1,0):                                                  # teeth: small, curved back, longer at the rear of the top jaw
            for s in(1,-1):
                for k in range(15):
                    u=.10+.055*k;i=min(int(head*u**.8),head-2);e=(U[i,-1 if s>0 else 0] if jaw else Lo[i,0 if s>0 else -1]);H=(.0021 if jaw else .0016)*(1+.9*(k>12 and jaw)+.3*np.sin(k*2.1)**2);b=e+[-s*.0009,(.0004 if jaw else -.0004),0];dn=-1 if jaw else 1
                    pt=[];w=np.linspace(0,1,4)
                    for t in w:
                        for g in np.linspace(0,2*np.pi,5):pt.append(b+np.array([np.cos(g)*.00034*(1-t*.95),dn*H*t,np.sin(g)*.00040*(1-t*.95)+.0010*t*t]))
                    add(np.array(pt),strip(4,5),[jaw,.25,0,1])
        for s in(1,-1):                                                   # forked tongue, lying in the lower jaw
            w=np.linspace(0,1,14);x=s*np.clip((w-.62)/.38,0,1)**1.3*.0036+s*.0003;c=np.stack([x,MID-.0012+.0014*np.sin(w*3)-.0016*w**2,.030-.046*w-.5],1);r=.00075*(1-.75*w);g=np.linspace(0,2*np.pi,7);p=(c[:,None]+r[:,None,None]*np.stack([np.cos(g)*1.3,np.sin(g)*.6,0*g],1)[None]).reshape(-1,3);add(p,strip(14,7),[0,1,0,1])
    P,I,C,N=np.vstack(B),np.vstack(BI),np.vstack(BC),np.vstack(BN)
    # one smooth normal across seams of the outer skin
    out_=C[:,1]==0;sk=out_&(C[:,2]==0);k=np.round(P/2e-6).astype('i8');idx=np.where(sk)[0];_,j=np.unique(k[idx],axis=0,return_inverse=True);j=j.ravel();g=np.zeros((j.max()+1,3));np.add.at(g,j,N[idx]);N[idx]=nrm(g[j]);return P,N,C,I
R={}
for tag,a in dict(h=(86,60,330,49,1),m=(30,18,110,21,0),l=(12,6,48,11,0)).items():
    P,N,C,I=make(*a)
    r=np.stack([P[:,0],P[:,1]-MID],1);k=(np.abs(P[:,2])<.3);print(tag,'tris',len(I),'outward',np.mean((N[k,:2]*r[k]).sum(1)>0));R[tag]=(P,N,C,I);save(out,**{tag+'v':P,tag+'n':N,tag+'c':C})
    I.ravel().astype('<i4').tofile(f'{out}/{tag}i')
P,N,C,I=R['h'];hd=I[P[I][:,:,2].mean(1)<-.40]
def col(p,c):
    a=np.full((len(p),3),.5);a[(c[:,1]>.4)&(c[:,1]<.9)]=[.7,.35,.35];a[c[:,2]>.5]=[.1,.1,.1];return a
def v(P,I,C,R_,op=0):
    P=P.copy();k=np.clip(HINGE-.5-P[:,2],0,1);s=np.where(C[:,0]>.75,1,np.where(C[:,0]<.25,-1,0));a=op*np.where(s>0,.5,.8)*s;P[:,1]+=k*np.sin(a);P[:,2]+=k*(1-np.cos(a));t,b=dense(P,I,500000);N=normals(P,I);p=(P[I[t]]*b[...,None]).sum(1);q=nrm((N[I[t]]*b[...,None]).sum(1));return show(p,q,col(p,C[I[t,0]]),R_)
im=np.vstack([np.hstack([v(P,hd,C,SIDE),v(P,hd,C,TOP)]),np.hstack([v(P,hd,C,QUART),v(P,hd,C,QUART,1)]),np.hstack([v(P,hd,C,FRONT,1),v(P,hd,C,SIDE,1)])]);Image.fromarray(im).save(out+'/view.jpg')
