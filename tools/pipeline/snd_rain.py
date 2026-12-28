# The rain bed: placeholder, made from filtered noise and a few thousand drops.
import sys,numpy as np,soundfile as sf
from scipy.signal import butter,sosfilt
R=48000;n=R*10;g=np.random.default_rng(3)
def bp(x,a,b): return sosfilt(butter(2,[a,b],'band',fs=R,output='sos'),x)
x=bp(g.normal(size=n),700,9000)*.10+bp(g.normal(size=n),120,500)*.05
for _ in range(4200):
    i=g.integers(0,n-900);l=g.integers(90,700);t=np.arange(l)/R;x[i:i+l]+=np.sin(2*np.pi*g.uniform(900,5200)*t)*np.exp(-t*g.uniform(400,1500))*g.uniform(.01,.16)
k=R//2;y=x[k:].copy();w=np.linspace(0,1,k);y[-k:]=y[-k:]*(1-w)+x[:k]*w
sf.write(sys.argv[1],y/np.abs(y).max()*.7,R,format='OGG',subtype='VORBIS')
