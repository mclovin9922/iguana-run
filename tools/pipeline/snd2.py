# Heartbeat, scales on sand and the strike snap, added to snd.py's set.
import re
src=open(__file__.replace('snd2','snd')).read();exec(src[:src.index("t=T(12)")])
S=32000
b=60/132;L=int(S*b*4);x=np.zeros(L+S)
for i in range(4):
    for o,g,f in((0,1,52),(.30*b,.7,44)):
        n=int(.32*S);tt=np.arange(n)/S;a=int((i*b+o)*S);x[a:a+n]+=g*np.sin(2*np.pi*(f*tt+f*.6*(1-np.exp(-tt*30))/30))*np.exp(-tt*13)
x[:S]+=x[L:L+S];out('pulse',x[:L],.9)
d=4;tt=T(d);am=(.30+.70*np.clip(np.sin(2*np.pi*3.5*tt),0,1)**1.5)*(.8+.2*np.sin(2*np.pi*.75*tt))
g=np.zeros(len(tt))
for i in range(700):
    a=int(R.random()*(len(g)-400));g[a:a+300]+=N(300/S,3000,9000)*np.exp(-np.arange(300)/45)*R.uniform(.1,.6)
out('slide',(N(d,1400,6500)*.55+N(d,250,900)*.28+g*.5)*am,.7)
n=int(.34*S);tt=np.arange(n)/S
out('snap',bp(R.normal(size=n),900,7000)*np.exp(-tt*60)*1.2+bp(R.normal(size=n),120,700)*np.exp(-((tt-.045)/.03)**2)*2.2+np.sin(2*np.pi*70*tt)*np.exp(-tt*22),.9)
