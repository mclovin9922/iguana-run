# Real recorded human screams, all CC0 on Freesound (via FSD50K): screams.py <raw dir> <out dir>
# Trims each take, evens the level, drives it a little and sets it outdoors.
import sys,os,glob,subprocess,numpy as np,soundfile as sf
from scipy.signal import resample_poly,butter,sosfilt,fftconvolve
raw,out=sys.argv[1:3];os.makedirs(out,exist_ok=True)
# kind: [(freesound id, start, end)] in seconds after the first sound; None = to the end
K={'taken':[('257691',0,None),('243376',0,None),('149825',0,None),('178313',0,None),('132828',0,None),('391362',0,3.2)],
 'caught':[('131709',0,'gap'),('396799',0,None),('243380',0,None),('249791',0,None),('345450',0,None),('343965',0,None),('203594',0,None)],
 'grief':[('345933',0,None),('343891',0,None),('336538',0,3.4),('344047',0,None)],
 'panic':[('220311',0,None),('68136',0,None),('241591',0,None),('336537',0,None)],
 'hurt':[('344416',0,None),('344415',0,None),('344407',0,None),('344417',0,None)],
 'breath':[('234335',0,None)]}
rng=np.random.default_rng(2);sr=32000
n=int(1.5*sr);ir=rng.normal(size=n)*np.exp(-np.arange(n)/sr*4.2);ir=sosfilt(butter(2,[250,2600],'band',output='sos',fs=sr),ir);ir[:int(.045*sr)]=0
for d in(.11,.19):ir[int(d*sr)]+=6*rng.uniform(.6,1)                 # cliffs either side of the beach
ir/=np.sqrt((ir**2).sum())
for f in glob.glob(out+'/*.ogg'):os.remove(f)
for k,v in K.items():
    for i,(a,s0,s1) in enumerate(v):
        x,s=sf.read(f'{raw}/{a}.wav');x=x.mean(1) if x.ndim>1 else x;x=resample_poly(x,sr,s)
        x=sosfilt(butter(2,110,'high',output='sos',fs=sr),x);e=np.sqrt(np.convolve(x**2,np.ones(640)/640,'same'));on=np.where(e>e.max()*.10)[0];x=x[max(0,on[0]-300):min(len(x),on[-1]+2500)];e=e[max(0,on[0]-300):][:len(x)]
        if s1=='gap':
            q=np.where((e<e.max()*.06)&(np.arange(len(e))>.7*sr))[0];s1=min((q[0]/sr if len(q) else 2.6),3.0)
        x=x[int(s0*sr):None if s1 is None else int(s1*sr)];t=min(int(.10*sr),len(x)//4);x[-t:]*=np.linspace(1,0,t);x[:60]*=np.linspace(0,1,60)
        loud=np.sqrt(np.mean(np.sort(x**2)[-len(x)//3:]));x=x/loud*.20
        if k!='breath':
            x=np.tanh(x*2.1)/1.5;w=fftconvolve(np.r_[x,np.zeros(int(1.1*sr))],ir)[:len(x)+int(1.1*sr)];y=np.r_[x,np.zeros(int(1.1*sr))]+w*(.10 if k in('caught','hurt') else .17);y[-sr//4:]*=np.linspace(1,0,sr//4)
        else:y=np.tanh(x)
        y=y/abs(y).max()*.93;sf.write('/tmp/v.wav',y,sr);subprocess.run(['ffmpeg','-v','error','-y','-i','/tmp/v.wav','-ac','1','-c:a','libvorbis','-q:a','3',f'{out}/{k}{i}.ogg'],check=True);print(k,i,a,round(len(x)/sr,2),end=' | ')
