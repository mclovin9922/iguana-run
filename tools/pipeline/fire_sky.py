# The crater's sky: fire_sky.py the_sky_is_on_fire_2k.hdr (Poly Haven, CC0) out.hdr
# Keeps the clouds, darkens them, and puts burning mountains and a sea of cloud where the town was.
import sys,numpy as np
from scipy.ndimage import zoom,gaussian_filter
def read(p):
    b=open(p,'rb').read(); i=b.index(b'\n\n')+2; j=b.index(b'\n',i); d=b[i:j].split(); h,w=int(d[1]),int(d[3]); D=np.frombuffer(b[j+1:],np.uint8); o=np.zeros((h,w,4),np.uint8); p=0
    for y in range(h):
        p+=4
        for c in range(4):
            x=0
            while x<w:
                n=int(D[p]);p+=1
                if n>128: o[y,x:x+n-128,c]=D[p];p+=1;x+=n-128
                else: o[y,x:x+n,c]=D[p:p+n];p+=n;x+=n
    return o[...,:3]*np.exp2(o[...,3:].astype(float)-136)
r=read(sys.argv[1]); h,w=r.shape[:2]; R=np.random.default_rng(4)
def noise(ax,ay,oct=6,seed=1):      # wraps round the horizon
    g=np.random.default_rng(seed); o=np.zeros((h,w)); a=1.0
    for k in range(oct):
        nx,ny=ax*2**k,ay*2**k; q=g.random((ny+3,nx)); q=np.concatenate([q,q[:,:3]],1)
        X=np.arange(w)*nx/w; Y=np.arange(h)*ny/h; x0=X.astype(int); y0=Y.astype(int); fx=X-x0; fy=(Y-y0)[:,None]; fx=fx*fx*(3-2*fx); fy=fy*fy*(3-2*fy)
        o+=a*((q[y0][:,x0]*(1-fx)+q[y0][:,x0+1]*fx)*(1-fy)+(q[y0+1][:,x0]*(1-fx)+q[y0+1][:,x0+1]*fx)*fy); a*=.5
    return o/(2-2*.5**oct)
hz=h//2; Y=((np.arange(h)-hz)/h*np.pi)[:,None]      # radians below the horizon
# Clouds: only what is above the roofs, drawn down to the horizon
top=int(h*.415); up=r[:top].copy(); src=np.clip((np.arange(hz+30)/(hz+30)*top),0,top-1); i=src.astype(int); sky=up[i]
lum=sky@np.array([.25,.65,.10]); sky=sky*(1.5/(1.5+lum))[...,None]      # nothing blows out
smoke=noise(7,9,7,3); smoke2=noise(13,15,6,8); el=np.clip(-Y[:hz+30],0,1.6)
veil=np.clip((smoke[:hz+30]*.62+smoke2[:hz+30]*.38-.42)*5.0,0,1)*(.35+.65*np.clip(el*1.8,0,1))
g=sky@np.array([.3,.6,.1]); warm=np.dstack([g*1.75,g*.70,g*.42]); near=np.cos((np.arange(w)/w-.51)*2*np.pi)*.5+.5; k=np.clip(np.exp(-el*2.6)*(.35+.65*near[None]**2)*1.15,0,1)[...,None]
cold=np.dstack([g*.50,g*.60,g*.82]); sky=(sky*.25+cold*.75)*(1-k)*.62+(sky*.45+warm*.75)*k
under=np.exp(-el*3.2); ash=np.dstack([.020+.42*under*smoke[:hz+30]**2,.014+.105*under*smoke[:hz+30]**2,.022+.035*under*smoke[:hz+30]**2])
sky=sky*(1-veil*.86)[...,None]+ash*veil[...,None]*1.3
o=np.zeros_like(r); o[:hz+30]=sky
# A sea of cloud, glowing from beneath
yy=np.clip(Y,0,1.6); n=noise(16,60,6,5); n2=noise(9,26,6,6); f=np.clip(1.5-2.4*np.abs(n-.5)*2,0,1.5)*n2
haze=o[hz-26:hz-6].mean(0); haze=gaussian_filter(haze,(60,0),mode='wrap')
glow=np.clip((noise(6,16,6,11)-.52)*5,0,1)**1.5*np.exp(-yy*.9)
sea=np.dstack([.022+.060*f,.022+.050*f,.034+.072*f])+glow[...,None]*np.array([.85,.17,.03])*n[...,None]
mist=haze[None]*np.array([.30,.27,.33])*(.75+.5*n[...,None]); k=np.exp(-yy*7)[...,None]; sea=sea*(1-k)+mist*k; sea=np.where((np.arange(h)>=hz)[:,None,None],sea,0)
# Mountains, far ones first, each burning at the top
x=np.arange(w)/w
def ridge(seed,ax): return noise(ax,1,7,seed)[0]
for far,(peaks,base,col,sd) in enumerate([([(.08,.10,.10),(.36,.13,.12),(.60,.085,.09),(.86,.12,.11)],.018,.42,21),([(.22,.21,.10),(.47,.15,.08),(.965,.19,.095)],.012,.16,22)]):
    H=base+.035*ridge(sd,10)+.018*ridge(sd+9,40)
    for cx,ph,wd in peaks:
        d=np.abs((x-cx+.5)%1-.5); H=np.maximum(H,ph*np.exp(-(d/wd*1.9)**1.25)*(.86+.28*ridge(sd+3,26))-0.0); H=np.where(d<wd*.10,np.minimum(H,ph*.80-.10*ph*(1-d/(wd*.10))),H)
    e=-Y; m=np.clip((H[None]-e)*h/np.pi,0,1); depth=np.clip((H[None]-e)/.2,0,1); tex=noise(60,60,5,sd+5)
    body=(haze[None]*col*.55+np.array([.012,.008,.011]))*(.55+.9*tex[...,None])+np.array([.10,.026,.008])*np.exp(-np.clip(e,0,1)*26)[...,None]
    for cx,ph,wd in peaks:                          # rivers of it down the sides, and the light over the top
        for s in range(5):
            slope=R.uniform(-.55,.55); down=np.clip((ph*.76-e)/(ph*.76),0,1); path=cx+slope*wd*down*.8+.0022*np.sin(down*9+s*2)+.0009*np.sin(down*23+s); d=np.abs((x[None]-path+.5)%1-.5)
            line=np.exp(-(d/(.0011+.0012*down))**2)*(e<ph*.76)*(e>0)*np.clip(1.15-down*R.uniform(.9,1.6),0,1)*(tex*1.6); body=body+line[...,None]*np.array([2.6,.62,.09])
        d=np.abs((x-cx+.5)%1-.5)[None]; halo=np.exp(-(d/.022)**2-((e-ph*.80)/.045)**2)*(.6 if far else .9)
        rise=np.clip((e-ph*.74)/.55,0,1); lean=cx+.05*rise**1.4; dp=np.abs((x[None]-lean+.5)%1-.5); pl=np.exp(-(dp/(.007+.055*rise))**2)*(e>ph*.70)*np.clip(1.1-rise,0,1)*np.clip(tex*2.2-.35,0,1.2)*.85; pl=np.clip(pl,0,1)
        plume=np.array([.030,.021,.026])+np.array([.75,.15,.03])*np.exp(-rise*9)[...,None]*tex[...,None]; o=o*(1-pl[...,None])+plume*pl[...,None]; o=o+halo[...,None]*np.array([1.2,.27,.04])
    o=o*(1-m[...,None])+body*m[...,None]
below=np.clip(.5-(-Y+.004+.010*(noise(26,40,5,31)-.5)*2)/.030,0,1)[...,None]; below=below*below*(3-2*below); o=o*(1-below)+np.where((np.arange(h)>=hz)[:,None,None],sea,mist)*below      # their feet stand in mist
o=np.clip(o,0,60)
m=np.maximum(o.max(2),1e-32); f,e=np.frexp(m); s=f*256/m; out=np.dstack([np.clip(o*s[...,None],0,255),np.clip(e+128,0,255)]).astype(np.uint8)
with open(sys.argv[2],'wb') as g:
    g.write(b'#?RADIANCE\nFORMAT=32-bit_rle_rgbe\n\n-Y %d +X %d\n'%(h,w))
    for y in range(h):
        g.write(bytes([2,2,w>>8,w&255]))
        for c in range(4):
            for x_ in range(0,w,128): k=out[y,x_:x_+128,c]; g.write(bytes([len(k)])+k.tobytes())
