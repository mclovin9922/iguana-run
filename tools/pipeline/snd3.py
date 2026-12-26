# Impacts, the bow, blowholes, rockfall and the shark's warning.
import re
src=open(__file__.replace('snd3','snd')).read();exec(src[:src.index("t=T(12)")])
S=32000
def env(n,a,d):
    t=np.arange(n)/S;return np.minimum(t/a,1)*np.exp(-t*d)
n=int(2.6*S);t=np.arange(n)/S;w=R.normal(size=n)
sub=np.sin(2*np.pi*(34*t+60*(1-np.exp(-t*16))/16))*env(n,.002,3.2)
x=sub*1.5+bp(w,60,500)*env(n,.002,5)*2.6+bp(w,500,5000)*env(n,.001,16)*1.6
g=np.zeros(n)
for i in range(260):
    a=int((.12+R.random()**1.6*1.9)*S);k=int(R.uniform(80,500));e=min(k,n-a);g[a:a+e]+=(bp(R.normal(size=k+400),400,4500)[200:200+k]*np.exp(-np.arange(k)/k*5))[:e]*R.uniform(.1,.7)*np.exp(-a/S*1.1)
out('boom',np.tanh((x+g*.5)*1.5),.98)
n=int(1.5*S);t=np.arange(n)/S;p=np.cumsum(38+70*(t/1.5)**1.5+R.normal(size=n)*30)/S
cr=(np.sin(2*np.pi*p)>.94)*1.0;out('draw',bp(cr*R.uniform(.4,1,n),200,3200)*np.minimum(t/.2,1)*(1+t),.8)
n=int(.9*S);t=np.arange(n)/S
out('loose',np.sin(2*np.pi*(150*t+90*(1-np.exp(-t*30))/30))*env(n,.001,14)+bp(R.normal(size=n),900,5200)*np.exp(-((t-.30)/.16)**2)*1.3+bp(R.normal(size=n),300,2500)*env(n,.001,45)*1.6,.9)
n=int(1.7*S);t=np.arange(n)/S
out('vent',bp(R.normal(size=n),250,6500)*env(n,.03,2.6)*1.4+bp(R.normal(size=n),40,220)*env(n,.02,4)*2,.85)
n=int(1.6*S);x=np.zeros(n)
for i in range(16):
    a=int(R.random()**1.3*1.2*S);k=min(int(.3*S),n-a);x[a:a+k]+=(bp(R.normal(size=int(.3*S)),50,900)*env(int(.3*S),.002,22))[:k]*R.uniform(.4,1.3)
out('crack',x,.9)
n=int(3.2*S);t=np.arange(n)/S;x=np.zeros(n)
for a0,f,g in((0,46,.8),(.55,49,.9),(1.1,46,1.0),(1.5,49,1.1),(1.85,46,1.2),(2.15,49,1.35)):
    a=int(a0*S);k=n-a;tt=np.arange(k)/S;e=np.minimum(tt/.03,1)*np.exp(-tt*3.4)
    x[a:]+=g*e*sum(np.sin(2*np.pi*f*h*tt+h)/h**1.15 for h in range(1,9))
out('menace',np.tanh(x*.8),.95)
