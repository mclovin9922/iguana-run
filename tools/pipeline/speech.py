# More real people, all CC0 on Freesound (via FSD50K): speech.py <raw dirs, comma separated> <out dir>
# Spoken lines are kept clearer than the screams in screams.py: less drive, less cliff.
import sys,os,subprocess,numpy as np,soundfile as sf
from scipy.signal import resample_poly,butter,sosfilt,fftconvolve
raw,out=sys.argv[1].split(','),sys.argv[2]
# kind: (first number, [(freesound id, seconds in, seconds long; 0 = to the end)])
K={'taken':(6,[('321230',0,0),('166154',0,3.0),('353086',0,2.6)]),
 'caught':(7,[('343915',0,0),('343954',0,0),('343948',0,0)]),
 'grief':(4,[('345463',0,0),('345466',0,0),('172080',.2,1.6)]),
 'hurt':(4,[('256603',.2,.8),('256603',3.4,.8),('319104',2.8,.8),('399626',0,0),('332451',.5,1.4)]),
 'warn':(0,[('67627',0,0),('346869',1.2,1.9),('346869',2.8,1.8),('45603',0,0),('45604',0,0),('162263',1.6,.9)]),
 'go':(0,[('161967',0,0),('134696',0,0),('241581',0,0),('161340',0,0)]),
 'shock':(0,[('333360',.6,2.6),('395828',0,0),('421690',.4,.9),('241578',0,0),('241583',0,0),('353104',0,0),('343872',0,0),('343887',0,0),('242628',0,0),('242629',0,0),('241549',0,0),('241495',0,0),('343952',0,0)]),
 'doom':(0,[('241577',0,0),('351598',2.3,2.6),('241484',0,0)]),
 'effort':(0,[('218893',0,.5),('218893',1.7,.5),('218893',5.4,.5),('218895',0,.5),('218895',1.4,.5),('218895',2.9,.5),('319104',4.7,.6)]),
 'yes':(0,[('343957',0,0),('343877',0,0),('353103',0,0),('242636',0,0),('345423',0,0),('345424',0,0),('155892',0,0),('340363',0,1.0),('274510',0,0)]),
 'gasp':(0,[('343878',0,0),('343909',0,0),('318078',0,0)]),
 'smirk':(0,[('166135',0,0),('166138',0,1.2),('343964',0,0),('343969',0,0)]),
 'curse':(0,[('343967',0,0),('242645',0,0),('241471',0,0)])}
rng=np.random.default_rng(4);R=32000
n=int(1.3*R);ir=rng.normal(size=n)*np.exp(-np.arange(n)/R*5);ir=sosfilt(butter(2,[250,2600],'band',output='sos',fs=R),ir);ir[:int(.05*R)]=0;ir/=np.sqrt((ir**2).sum())
for k,(first,v) in K.items():
    for j,(a,s0,l) in enumerate(v):
        f=next(p for p in (f'{r}/{a}.wav' for r in raw) if os.path.exists(p));x,s=sf.read(f);x=x.mean(1) if x.ndim>1 else x;x=resample_poly(x,R,s)
        x=x[int(s0*R):][:int(l*R) if l else None];x=sosfilt(butter(2,110,'high',output='sos',fs=R),x)
        e=np.sqrt(np.convolve(x**2,np.ones(640)/640,'same'));on=np.where(e>e.max()*.09)[0];x=x[max(0,on[0]-500):on[-1]+2200]
        t=min(int(.07*R),len(x)//4);x[-t:]*=np.linspace(1,0,t);x[:100]*=np.linspace(0,1,100)
        x=x/np.sqrt(np.mean(np.sort(x**2)[-len(x)//3:]))*.2;x=np.tanh(x*1.5)/1.2
        p=np.r_[x,np.zeros(int(.8*R))];y=p+fftconvolve(p,ir)[:len(p)]*(.03 if k in('effort','gasp') else .09);y[-R//5:]*=np.linspace(1,0,R//5);y=y/abs(y).max()*(.55 if k in('effort','gasp') else .9)
        sf.write('/tmp/v.wav',y,R);subprocess.run(['ffmpeg','-v','error','-y','-i','/tmp/v.wav','-ac','1','-c:a','libvorbis','-q:a','3',f'{out}/{k}{first+j}.ogg'],check=True)
    print(k,first+len(v),end=', ')
