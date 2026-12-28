# The volcano: rumble, boiling, skulls, salt, fire changing backs, steam, and the eruption. All synthesised.
src=open(__file__.replace('snd6','snd')).read();exec(src[:src.index("t=T(12)")])
def env(n,a,d):
    t=np.arange(n)/S;return np.minimum(t/a,1)*np.exp(-t*d)
def nz(n,lo,hi): x=bp(R.normal(size=n),lo,hi);return x/np.abs(x).max()
n=int(2.8*S);t=np.arange(n)/S;out('rumble',(nz(n,28,130)+nz(n,130,420)*.45*(.5+.5*nz(n,3,14)))*np.minimum(t/.5,1)*np.minimum((2.8-t)/.7,1),.95)
n=int(2.6*S);x=np.zeros(n)
for i in range(46):
    a=int(R.uniform(0,2.35)*S);k=min(int(R.uniform(.06,.2)*S),n-a);tt=np.arange(k)/S;f=R.uniform(70,240);x[a:a+k]+=R.uniform(.3,1)*np.sin(2*np.pi*(f*tt+f*3.2*tt**2))*np.abs(np.sin(np.pi*tt/tt[-1]))**.6
out('bubbles',x+nz(n,60,300)*.25*np.sin(np.pi*np.arange(n)/n),.85)
n=int(.9*S);t=np.arange(n)/S;out('clash',np.sin(2*np.pi*(58*t+150*(1-np.exp(-t*45))/45))*env(n,.001,9)*1.4+nz(n,250,4200)*env(n,.0006,42)*1.5+sum(np.sin(2*np.pi*q*t)*np.exp(-t*16) for q in(410,683,1120))*.25,.98)
n=int(.6*S);t=np.arange(n)/S;out('sneeze',nz(n,900,7500)*(np.exp(-((t-.05)/.03)**2)*.35+np.minimum(np.maximum(t-.12,0)/.012,1)*np.exp(-np.maximum(t-.12,0)*13))+np.sin(2*np.pi*np.interp(t,[0,.12,.3],[300,520,210])*t)*np.exp(-((t-.13)/.03)**2)*.4,.85)
n=int(1.1*S);t=np.arange(n)/S;out('steal',nz(n,300,2600)*np.sin(np.pi*np.minimum(t/.55,1))**2+sum(np.sin(2*np.pi*q*t)*np.where(t>a,1,0)*np.exp(-np.maximum(t-a,0)*7) for a,q in((.34,392),(.42,587),(.50,784)))*.5,.8)
n=int(1.4*S);t=np.arange(n)/S;out('sizzle',nz(n,2600,11000)*(.55+.45*np.abs(nz(n,8,60)))*np.minimum(t/.03,1)*np.exp(-t*2.6),.6)
n=int(5*S);t=np.arange(n)/S;x=np.sin(2*np.pi*(26*t+70*(1-np.exp(-t*9))/9))*np.exp(-t*1.1)*1.5+nz(n,30,260)*np.minimum(t/.02,1)*(np.exp(-t*.7))*1.6+nz(n,260,3400)*np.exp(-t*2.4)*.8
for i in range(16): a=int(R.uniform(.5,4.2)*S);k=min(int(.3*S),n-a);tt=np.arange(k)/S;x[a:a+k]+=R.uniform(.15,.5)*nz(k,90,1600)*np.exp(-tt*22)
out('erupt',x*np.minimum((5-t)/.8,1),.98)
