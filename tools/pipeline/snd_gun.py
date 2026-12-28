# The men who are after the birds: a pump-action being worked, and the shot.
src=open(__file__.replace('snd_gun','snd')).read();exec(src[:src.index("t=T(12)")])
S=32000
def env(n,a,d):
    t=np.arange(n)/S;return np.minimum(t/a,1)*np.exp(-t*d)
n=int(.62*S);x=np.zeros(n)
for a0,f,g in((.02,900,.8),(.06,2100,.6),(.30,1100,1.0),(.335,2600,.8)):
    a=int(a0*S);k=n-a;tt=np.arange(k)/S
    x[a:]+=g*(bp(R.normal(size=k),500,6500)*np.exp(-tt*70)*1.8+sum(np.sin(2*np.pi*f*m*tt+m)*np.exp(-tt*(45+20*m))/m for m in(1,1.62,2.41))*.5)
a=int(.09*S);b=int(.29*S);x[a:b]+=bp(R.normal(size=b-a),900,3800)*np.sin(np.linspace(0,np.pi,b-a))*.35
out('pump',np.tanh(x*1.4),.92)
n=int(2.4*S);t=np.arange(n)/S;w=R.normal(size=n)
x=bp(w,300,9000)*env(n,.0006,26)*3.2+bp(w,70,700)*env(n,.001,9)*3+np.sin(2*np.pi*(48*t+70*(1-np.exp(-t*30))/30))*env(n,.001,8)*1.4
for d,g in((.17,.34),(.31,.24),(.52,.16),(.83,.10)):          # off the cliffs
    a=int(d*S);x[a:]+=bp(w,150,2200)[:n-a]*np.exp(-t[:n-a]*6)*g*2.2
out('shot',np.tanh(x*1.3),.97)
