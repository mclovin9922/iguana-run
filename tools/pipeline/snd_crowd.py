# A resort full of people, made of the recorded voices already in the game: snd_crowd.py <assets/audio>
import sys,glob,numpy as np,soundfile as sf
from scipy.signal import butter,sosfilt,resample
A=sys.argv[1];SR=24000;R=np.random.default_rng(5)
def rd(f):
    x,r=sf.read(f);x=x.mean(1) if x.ndim>1 else x;x=resample(x,int(len(x)*SR/r)) if r!=SR else x;return x/(abs(x).max()+1e-9)
V={k:[rd(f) for f in sorted(glob.glob(f'{A}/vo/{k}[0-9]*.ogg'))] for k in 'yes smirk go warn panic shock gasp effort curse'.split()}
def pitch(x,k): return resample(x,int(len(x)/k))
def filt(x,lo,hi): return sosfilt(butter(2,[lo,hi],'band',fs=SR,output='sos'),x)
def room(x,s=.5,n=9):
    y=x.copy()
    for i in range(n): d=int(SR*R.uniform(.02,s));y[d:]+=x[:-d]*.5*np.exp(-d/SR*5)
    return y
def lay(sec,kinds,n,lo,hi,k0,k1,wrap=False,when=None,grain=None):
    N=int(sec*SR);y=np.zeros(N)
    for i in range(n):
        k=kinds[R.integers(len(kinds))];x=pitch(V[k][R.integers(len(V[k]))],R.uniform(k0,k1))
        if grain: g=min(len(x),int(R.uniform(*grain)*SR));a=R.integers(0,len(x)-g+1);x=x[a:a+g]*np.hanning(g)
        a=int((when() if when else R.uniform(0,sec))*SR);g=R.uniform(.25,1.0)
        if wrap: idx=(a+np.arange(len(x)))%N;np.add.at(y,idx,x*g)
        else: x=x[:max(0,N-a)];y[a:a+len(x)]+=x*g
    return filt(y,lo,hi)
def out(n,x,peak=.8): x=np.tanh(x/(np.percentile(abs(x),99.7)+1e-9)*.9);sf.write(f'{A}/{n}.ogg',(x/abs(x).max()*peak).astype('f4'),SR,format='OGG',subtype='VORBIS');print(n,round(len(x)/SR,1))
out('crowd',lay(14,['yes','smirk','go','warn'],420,180,1700,.72,1.15,True,None,(.12,.4)),.6)      # chatter, too far off to make out
out('riot',lay(12,['panic','warn','shock','go'],110,200,4200,.8,1.3,True),.8)
out('gasp_all',room(lay(2.2,['gasp','shock'],26,250,5000,.85,1.3,False,lambda:abs(R.normal(.12,.10)))))
out('panic_all',room(lay(3.6,['panic','shock','warn'],34,220,5000,.85,1.3,False,lambda:abs(R.normal(.25,.45)))))
c=np.zeros(int(4.5*SR))
for i in range(900):
    a=int(min(4.3,abs(R.normal(1.5,1.1)))*SR);n=int(SR*.02);x=R.normal(size=n)*np.exp(-np.arange(n)/SR*260);c[a:a+n]+=x*R.uniform(.1,.5)
ch=lay(4.5,['yes','go'],40,220,5500,.85,1.35,False,lambda:abs(R.normal(.4,.55)));out('cheer_all',room(ch/abs(ch).max()+filt(c,900,5000)*.55)*np.r_[np.ones(int(3*SR)),np.linspace(1,0,int(1.5*SR))])
# a bright horn call: something is coming
t=lambda s:np.arange(int(s*SR))/SR
def horn(f,s): u=t(s);e=np.minimum(u/.03,1)*np.minimum((s-u)/.12,1);v=f*(1+.004*np.sin(2*np.pi*5.5*u)*np.minimum(u/.3,1));ph=2*np.pi*np.cumsum(v)/SR;return e*sum(np.sin(k*ph)/k**1.15*np.exp(-((k*f-1100)/1900)**2) for k in range(1,14))
y=np.zeros(int(3.0*SR));at=0
for f,s in [(392,.16),(392,.16),(523.3,.20),(659.3,.30),(784,1.3)]:
    for m in (1,.5,1.26 if s>1 else 1.003): x=horn(f*m,s+.08);y[int(at*SR):int(at*SR)+len(x)]+=x*.5
    at+=s+.02
out('fanfare',room(y,.35))
