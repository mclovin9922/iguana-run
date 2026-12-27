# The arenas: cat, cleaning cart, the risen, a hill changing hands, points won. All synthesised.
src=open(__file__.replace('snd5','snd')).read();exec(src[:src.index("t=T(12)")])
S=32000
def env(n,a,d):
    t=np.arange(n)/S;return np.minimum(t/a,1)*np.exp(-t*d)
def loop(x,k=9600): y=x[k:].copy();w=np.linspace(0,1,k);y[-k:]=y[-k:]*(1-w)+x[:k]*w;return y
def voice(f,n,form):       # a throat: buzz through a few resonances
    p=np.cumsum(f)/S;b=2*(p%1)-1;return sum(g*bp(b,c*.82,c*1.2) for c,g in form)
n=int(4.3*S);t=np.arange(n)/S
f=np.interp(t%2.0,[0,.5,1.1,1.6,2],[210,330,300,190,210])*(1+.02*np.sin(2*np.pi*27*t));am=.55+.45*np.sin(2*np.pi*27*t)**2
out('hunt_cat',loop(voice(f,n,[(700,1),(1350,.8),(2600,.35)])*am*(.6+.4*np.sin(np.pi*(t%2)/2))+bp(R.normal(size=n),1500,5000)*.10),.8)
x=np.zeros(n)
for i in range(int(4.3*11)):
    a=int((i/11+R.uniform(-.012,.012)+.02)*S);k=min(int(.11*S),n-a);tt=np.arange(k)/S;x[a:a+k]+=R.uniform(.4,1)*np.exp(-tt*46)*sum(np.sin(2*np.pi*q*tt+q) for q in (R.uniform(900,1150),R.uniform(2100,2500),R.uniform(3700,4300)))
out('hunt_cart',loop(x*.5+bp(R.normal(size=n),60,420)*(1+.4*np.sin(2*np.pi*5.5*t))*.9),.85)
f=np.interp(t%2.0,[0,.7,1.4,2],[62,84,70,62])*(1+.05*bp(R.normal(size=n),5,60))
out('hunt_risen',loop(np.tanh(voice(f,n,[(320,1),(640,.9),(1500,.5),(2900,.25)])*2.2)*(.55+.45*np.sin(np.pi*(t%2)/2)**2)+bp(R.normal(size=n),500,3500)*.25*np.sin(np.pi*(t%2)/2)**4),.85)
n=int(1.0*S);t=np.arange(n)/S;f=np.interp(t,[0,.12,.5,1],[260,640,520,240]);out('yowl',voice(f*(1+.03*np.sin(2*np.pi*31*t)),n,[(900,1),(1700,.8),(3100,.4)])*np.minimum(t/.03,1)*np.exp(-t*2.6)+bp(R.normal(size=n),2500,8000)*env(n,.02,6)*.5,.95)
n=int(.7*S);t=np.arange(n)/S;out('butt',np.sin(2*np.pi*(70*t+110*(1-np.exp(-t*40))/40))*env(n,.001,13)*1.3+bp(R.normal(size=n),300,3200)*env(n,.0008,60)*1.6,.97)
n=int(1.6*S);t=np.arange(n)/S;x=np.zeros(n)
for a0,q in((0,1318.5),(.07,1975.5),(.14,2637)): a=int(a0*S);k=n-a;tt=np.arange(k)/S;x[a:]+=np.exp(-tt*5.5)*(np.sin(2*np.pi*q*tt)+.4*np.sin(2*np.pi*q*2.76*tt)*np.exp(-tt*9))
out('prize',x,.6)
n=int(3.6*S);t=np.arange(n)/S;out('toll',sum(g*np.sin(2*np.pi*98*h*t+h)*np.exp(-t*d) for h,g,d in((.5,.7,.7),(1,1,.9),(1.19,.8,1.1),(1.5,.5,1.5),(2,.7,1.7),(2.74,.4,2.6),(3.76,.3,4)))+bp(R.normal(size=n),900,4000)*env(n,.001,30)*.5,.9)
n=int(1.7*S);t=np.arange(n)/S;out('turn',np.tanh(voice(np.interp(t,[0,.5,1.7],[70,150,58])*(1+.08*bp(R.normal(size=n),8,70)),n,[(380,1),(820,.9),(1900,.5)])*2.6)*np.minimum(t/.12,1)*np.exp(-t*1.4)+bp(R.normal(size=n),50,300)*env(n,.02,3),.95)
n=int(2.2*S);t=np.arange(n)/S;out('beam',sum(np.sin(2*np.pi*q*t+q)*np.minimum(t/(.2+i*.1),1)*np.exp(-t*(1.2+i*.2))/(i+1.5) for i,q in enumerate((329.6,493.9,659.3,987.8,1318.5)))+bp(R.normal(size=n),3000,9000)*env(n,.3,2)*.12,.55)
