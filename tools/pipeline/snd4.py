# Placeholders: one voice and one kill for every hunter, claws on three grounds, far birds, low drums.
src=open(__file__.replace('snd4','snd')).read();exec(src[:src.index("t=T(12)")])
R=np.random.default_rng(44)
def env(n,a,d):
    t=np.arange(n)/S;return np.minimum(t/a,1)*np.exp(-t*d)
def add(x,at,y,g=1.):          # mixes in, wrapping round the end so loops have no seam
    i=(int(at*S)+np.arange(len(y)))%len(x);np.add.at(x,i,y*g)
def nz(n,lo,hi):
    y=bp(R.normal(size=n+800),lo,hi)[400:400+n];return y/np.abs(y).max()
def voice(f0,n,forms,rough=0.):   # a throat: buzz through a few resonances
    p=np.cumsum(f0*(1+rough*bp(R.normal(size=n),20,90)*8))/S;b=2*(p%1)-1
    return sum(g*bp(b,f*.82,f*1.2) for f,g in forms)
def even(n,x,want=.2):          # every hunter equally loud, so distance is what you hear
    x=x/np.abs(x).max();g=1.
    for _ in range(40):
        if np.sqrt((np.tanh(x*g)**2).mean())>=want:break
        g*=1.12
    y=np.tanh(x*g);out(n,y,.85*min(1,want/np.sqrt((y**2).mean())))
# --- while they hunt: loops -------------------------------------------------
L=int(2.4*S);x=np.zeros(L)                          # hawk: heavy wingbeats, air whistling through feathers
for k in range(6):
    n=int(.34*S);t=np.arange(n)/S;add(x,k*.4,nz(n,140,900)*np.exp(-((t-.12)/.055)**2),1.);add(x,k*.4+.05,nz(n,1800,4200)*np.exp(-((t-.12)/.05)**2),.35)
even('hunt_hawk',x+.10*nz(L,2400,3600))
L=int(3*S);t=np.arange(L)/S;w=(.5+.5*np.sin(2*np.pi*5/3*t))**2      # snake: dry scales, side to side, a hiss on top
x=N(3,3200,9500)*(.25+w)+N(3,900,2600)*w*.4
for i in range(260):add(x,R.random()*3,nz(200,2500,9000)*np.exp(-np.arange(200)/35),R.uniform(.1,.6))
even('hunt_snake',x)
L=int(3.2*S);x=N(3.2,60,340)*.35                     # shark: two low notes closing in, water rushing over
for a,f in((0,82),(.42,87),(1.6,82),(2.02,87)):
    n=int(.8*S);tt=np.arange(n)/S;add(x,a,np.tanh(2.2*sum(np.sin(2*np.pi*f*h*tt)/h**.45 for h in range(1,9)))*env(n,.05,3.6),.9)
even('hunt_shark',x)
L=int(2.4*S);x=np.zeros(L)                           # sea lion: hoarse barks in threes
for a,g in((0,1),(.42,.9),(.84,1),(1.55,.8),(1.95,.9)):
    n=int(.30*S);tt=np.arange(n)/S;add(x,a,voice(190-100*tt,n,((390,1.),(700,.8),(1500,.2)),.5)*np.minimum(tt/.02,1)*np.clip((.30-tt)/.09,0,1),g)
even('hunt_sealion',x)
L=int(2.0*S);x=np.zeros(L)                           # moray: wet clicking jaws, gulping bubbles
for a in np.cumsum([0,.21,.19,.17,.15,.13,.11,.09,.08,.07,.07,.06]):
    n=int(.05*S);add(x,a,nz(n,1900,7000)*env(n,.0006,120),1.)
for i in range(16):
    n=int(R.uniform(.05,.11)*S);tt=np.arange(n)/S;f=R.uniform(260,620);add(x,R.random()*2,np.sin(2*np.pi*(f*tt+f*4*tt*tt))*np.sin(np.pi*tt*S/n),R.uniform(.08,.2))
even('hunt_eel',x)
L=int(3*S);x=N(3,70,420)*(.6+.4*lp(3,2))             # boulder: grinding, knocking its way down
for i in range(13):n=int(.22*S);add(x,R.random()*3,nz(n,90,1500)*env(n,.002,24),R.uniform(.6,1.6))
even('hunt_boulder',x)
# --- the kill ---------------------------------------------------------------
def snap(n,c=6):
    x=np.zeros(n)
    for i in range(c):k=int(.05*S);a=int(R.random()**2*.16*S);x[a:a+k]+=nz(k,900,7500)*env(k,.0005,95)*R.uniform(.5,1.2)
    return x
n=int(1.1*S);t=np.arange(n)/S;p=np.cumsum(2900-1300*t+300*np.sin(2*np.pi*36*t))/S*2*np.pi
out('kill_hawk',nz(n,90,900)*env(n,.002,16)*1.6+snap(n,5)+.75*(np.sin(p)+.5*np.sin(2*p))*np.clip((t-.10)/.03,0,1)*np.exp(-t*4),.95)
out('kill_snake',nz(n,3000,9500)*env(n,.004,9)*.9+snap(n,9)*1.2+.9*np.interp(t,[0,.25,.4,.75,1.1],[0,0,1,.5,0])*nz(n,120,520),.95)
n=int(1.6*S);t=np.arange(n)/S;b=sum(np.sin(2*np.pi*88*h*t)/h**.5 for h in range(1,8))
out('kill_shark',np.tanh(b*2)*env(n,.004,4)+nz(n,250,5200)*env(n,.02,4.5)*1.3+snap(n,12)*1.2,.98)
n=int(1.2*S);t=np.arange(n)/S
out('kill_sealion',voice(170-60*t,n,((430,1.),(850,.9),(2100,.35)),.9)*np.clip((.75-t)/.2,0,1)*3+nz(n,300,5000)*env(n,.01,6)+snap(n,5),.95)
n=int(.9*S);t=np.arange(n)/S
out('kill_eel',snap(n,10)*1.3+nz(n,200,1100)*env(n,.01,9)+.5*np.sin(2*np.pi*(420*t-190*t*t))*env(n,.02,8),.95)
n=int(1.3*S)
out('kill_boulder',nz(n,45,420)*env(n,.002,6)*2+snap(n,14)+nz(n,900,5000)*env(n,.002,20),.98)
n=int(.7*S)
out('kill_arrow',nz(n,120,1400)*env(n,.001,24)*1.6+nz(n,1200,6000)*env(n,.0008,55)+.4*np.sin(2*np.pi*88*np.arange(n)/S)*env(n,.002,9),.95)
# --- claws ------------------------------------------------------------------
for i in range(3):
    n=int(.15*S);x=nz(n,900,4200)*env(n,.012,34)*.8
    for k in range(3):m=int(.03*S);a=int((.01+.018*k)*S);x[a:a+m]+=nz(m,2500,8000)*env(m,.002,130)*.5
    out('claw_sand%d'%i,x,.45)
    x=np.zeros(n)
    for k in range(4):m=int(.02*S);a=int((.004+.017*k+R.random()*.006)*S);x[a:a+m]+=nz(m,2600,9500)*env(m,.0004,320)*R.uniform(.6,1)
    out('claw_rock%d'%i,x+nz(n,300,1200)*env(n,.001,60)*.25,.6);y=x
    out('claw_wet%d'%i,y*.6+nz(n,350,2600)*env(n,.004,30)*.9,.6)
# --- the place --------------------------------------------------------------
L=int(16*S);x=np.zeros(L)
for a in(0.7,1.25,1.7,5.2,8.8,9.3,9.75,10.2,13.6):
    n=int(R.uniform(.32,.55)*S);t=np.arange(n)/S;f=R.uniform(1350,1900)*(1+.32*np.sin(np.pi*t*S/n));y=(np.sin(2*np.pi*np.cumsum(f)/S)+.45*np.sin(4*np.pi*np.cumsum(f)/S))*np.sin(np.pi*t*S/n)**.7
    for k in range(7):add(x,a+k*.11,y,.8*.55**k)
out('gulls',bp(x,900,3600),.5)
b=60/84;L=int(8*b*S);x=np.zeros(L)
for bar in range(2):
    for k,g in((0,1.),(.5,.45),(1.5,.7),(2,.9),(3,.6),(3.5,.75)):
        n=int(.9*S);tt=np.arange(n)/S;add(x,(bar*4+k)*b,(np.sin(2*np.pi*(62*tt+2.*(1-np.exp(-tt*30))))+.5*np.sin(2*np.pi*124*tt)+.25*np.sin(2*np.pi*190*tt))*env(n,.003,5)+nz(n,120,700)*env(n,.001,45)*.5,g)
out('drums_low',x,.9)
# --- can the hunters be told apart? centre of the sound, and beats a second
import glob
for f in sorted(glob.glob(O+'hunt_*.ogg'))+sorted(glob.glob(O+'kill_*.ogg')):
    y=np.frombuffer(subprocess.run(['ffmpeg','-v','error','-i',f,'-f','f32le','-ac','1','-ar',str(S),'-'],capture_output=True).stdout,'f4');F=np.abs(np.fft.rfft(y))**2;q=np.fft.rfftfreq(len(y),1/S)
    e=np.convolve(np.abs(y),np.ones(1600)/1600,'same');E=np.abs(np.fft.rfft(e-e.mean()));w=np.fft.rfftfreq(len(e),1/S);E[(w<.8)|(w>14)]=0
    c=np.cumsum(F)/F.sum();print('%-18s %.1fs  mid %5d Hz  80%% within %d-%d  pulse %.1f/s  swing %.2f'%(f.split('/')[-1],len(y)/S,q[np.searchsorted(c,.5)],q[np.searchsorted(c,.1)],q[np.searchsorted(c,.9)],w[E.argmax()],e.std()/e.mean()))
