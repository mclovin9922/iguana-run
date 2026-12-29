# The crater's blows: a skull into ribs, light and full. snd9.py outdir
import sys,numpy as np,wave
from scipy.signal import butter,sosfilt
sr=44100; R=np.random.default_rng(3)
def flt(x,k,f): return sosfilt(butter(2,f,k,fs=sr,output='sos'),x)
def blow(sec,low,big):
    t=np.arange(int(sr*sec))/sr; f=low*(1+2.6*np.exp(-t*38)); body=np.sin(2*np.pi*np.cumsum(f)/sr)*np.exp(-t*(9 if big else 17))
    slap=flt(R.normal(size=t.size),'bandpass',[300,1900])*np.exp(-t*70)*2.2; bone=np.zeros_like(t)
    for d,fr in [(0,1450),(.011,980),(.019,2150)] if big else [(0,1500),(.009,1050)]: q=np.clip(t-d,0,None); bone+=(t>=d)*np.sin(2*np.pi*fr*q)*np.exp(-q*160)*.55
    air=flt(R.normal(size=t.size),'lowpass',420)*np.exp(-t*(7 if big else 15))*(1.7 if big else .8); grit=flt(R.normal(size=t.size)*(R.random(t.size)<.03),'highpass',1800)*np.exp(-t*8)*(2.4 if big else 1.0)
    x=body*1.25+slap+bone+air+grit; x=np.tanh(x*1.7); x*=np.clip((sec-t)/.08,0,1); return x/np.abs(x).max()*.93
for n,a in {'butt':(.55,72,False),'butt_big':(1.15,46,True)}.items():
    x=(blow(*a)*32767).astype('<i2'); w=wave.open(f'{sys.argv[1]}/{n}.wav','wb'); w.setparams((1,2,sr,0,'NONE','')); w.writeframes(x.tobytes()); w.close()
