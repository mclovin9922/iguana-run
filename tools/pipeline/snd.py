import numpy as np,subprocess,wave
R=np.random.default_rng(2);S=32000;O='/home/user/iguana-run/assets/audio/'
def T(d):return np.arange(int(S*d))/S
def bp(x,lo,hi):
    F=np.fft.rfft(x);f=np.fft.rfftfreq(len(x),1/S);g=1/(1+(lo/np.maximum(f,1))**4)/(1+(f/hi)**4);return np.fft.irfft(F*g,len(x))
def N(d,lo,hi):x=bp(R.normal(size=int(S*d)),lo,hi);return x/np.abs(x).max()
def out(n,x,g=.8):
    x=np.nan_to_num(x);x=np.tanh(x/np.abs(x).max()*1.3)*g
    p='build/pipeline/a.wav';w=wave.open(p,'wb');w.setnchannels(1);w.setsampwidth(2);w.setframerate(S);w.writeframes((x*32000).astype('<i2').tobytes());w.close()
    subprocess.run(['ffmpeg','-v','error','-y','-i',p,'-c:a','libvorbis','-q:a','3',O+n+'.ogg'],check=True)
def lp(d,f):   # periodic modulation helper
    t=T(d);return .5+.5*np.sin(2*np.pi*f*t)
t=T(12)
out('surf',N(12,60,900)*(.35+.65*lp(12,2/12)**2)+N(12,900,6000)*.5*lp(12,2/12)**5+N(12,30,120)*.5*lp(12,3/12))
out('wind',N(10,120,700)*(.6+.4*lp(10,.3))+N(10,1500,4000)*.1,.6)
out('under',N(10,25,220)+N(10,300,900)*.12*lp(10,.5),.7)
x=np.zeros(int(S*6))
for i in range(150):
    a=int(R.random()*(len(x)-900));e=np.exp(-np.arange(800)/110);x[a:a+800]+=N(.025,900,7000)*e*R.uniform(.2,1)
out('scurry',x,.6)
# war drums, 100 bpm, 4 bars
b=60/104;L=int(S*b*16);x=np.zeros(L+S)
def hit(at,f,d,g,ns):
    n=int(S*d);tt=np.arange(n)/S;s=np.sin(2*np.pi*(f*tt+f*.9*(1-np.exp(-tt*28))/28))*np.exp(-tt*5/d)+bp(R.normal(size=n),80,1800)*np.exp(-tt*38)*ns
    a=int(at*b*S);x[a:a+n]+=s*g
for bar in range(4):
    for k,g in[(0,1),(.75,.6),(1.5,.8),(2,.95),(2.5,.45),(3,.8),(3.25,.45),(3.5,.6),(3.75,.75)]:hit(bar*4+k,54 if g>.7 else 78,.8,g,.7)
    for k in range(16):hit(bar*4+k*.25,190,.12,.10+.08*(k%4==0),1.6)
x[:S]+=x[L:L+S];x=x[:L];tt=np.arange(L)/S
x+=.10*np.sign(np.sin(2*np.pi*round(41.2*L/S)*tt*S/L))*.5
out('drums',bp(x,28,7000),.8)
t=T(1.1);f=3100-900*t+260*np.sin(2*np.pi*31*t);p=np.cumsum(f)/S*2*np.pi
out('screech',(np.sin(p)+.5*np.sin(2*p)+.3*N(1.1,2000,7000))*np.minimum(t*30,1)*np.exp(-t*2.6))
t=T(.9);out('hiss',N(.9,2800,9500)*np.minimum(t*12,1)*np.exp(-t*3),.6)
t=T(.4);out('thud',np.sin(2*np.pi*(62*t+2.2*(1-np.exp(-t*40))))*np.exp(-t*11)+N(.4,100,1500)*np.exp(-t*32)*.8)
t=T(.9);out('splash',N(.9,300,6500)*np.minimum(t*60,1)*np.exp(-t*6)+N(.9,80,400)*np.exp(-t*9))
x=np.zeros(int(S*.45))
for i in range(16):
    a=int(R.random()**1.5*S*.3);x[a:a+1600]+=N(.05,500,5500)*np.exp(-np.arange(1600)/R.uniform(60,300))*R.uniform(.4,1)
out('crunch',x)
t=T(.75);f=250+90*np.sin(np.pi*t/.75);p=np.cumsum(f)/S*2*np.pi;out('bark',np.tanh(3*np.sin(p)+np.sin(p*.5)*2)*(.6+.4*np.sin(2*np.pi*27*t))*np.sin(np.pi*np.minimum(t/.75,1))**.5+N(.75,300,2500)*.2)
t=T(.5);out('pop',N(.5,150,4500)*np.exp(-t*9)+np.sin(2*np.pi*90*t)*np.exp(-t*14))
t=T(.16);out('scratch',N(.16,500,5500)*np.sin(np.pi*t/.16)**.7,.7)
t=T(.7);out('whoosh',N(.7,200,1600)*np.sin(np.pi*t/.7)**3)
def chord(fs,d,dl):
    t=T(d);x=0*t
    for i,f in enumerate(fs):
        s=np.maximum(t-i*dl,0);x+=(np.sin(2*np.pi*f*s)+.4*np.sin(4*np.pi*f*s)+.25*np.sin(6*np.pi*f*s))*np.minimum(s*18,1)*np.exp(-s*1.5)
    return x
out('win',chord([146.8,220,293.7,370,440],2.8,.13),.6);out('lose',chord([110,103.8,82.4],2.4,.2),.6)
