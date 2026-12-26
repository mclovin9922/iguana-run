# An incoming shell: whistle.py <out.ogg>
import sys,subprocess,numpy as np,soundfile as sf
sr=32000;T=1.3;t=np.arange(int(T*sr))/sr;u=t/T;rng=np.random.default_rng(4)
f=1750-1050*u**1.6+18*np.sin(2*np.pi*23*t);ph=2*np.pi*np.cumsum(f)/sr
n=np.convolve(rng.normal(size=len(t)),np.ones(5)/5,'same')
x=(np.sin(ph)+.35*np.sin(2.01*ph)+.18*np.sin(3.02*ph))*(1+.5*n)*.6+n*.35*u
x*=(.05+u**2.2)*np.minimum(1,(T-t)/.02);x=np.tanh(x*1.6);sf.write('/tmp/w.wav',x/abs(x).max()*.8,sr)
subprocess.run(['ffmpeg','-v','error','-y','-i','/tmp/w.wav','-c:a','libvorbis','-q:a','4',sys.argv[1]],check=True)
