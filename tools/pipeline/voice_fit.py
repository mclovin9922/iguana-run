# Trims, squeezes and slightly raises the raw voice takes: voice_fit.py <raw dir> <out dir> <skip,skip>
# Output is numbered 0..n per kind; view/sound.gd LINES must match the counts printed.
import sys,glob,os,re,subprocess,collections,numpy as np,soundfile as sf
raw,out,skip=sys.argv[1],sys.argv[2],set((sys.argv[3] if len(sys.argv)>3 else '').split(','));os.makedirs(out,exist_ok=True);C=collections.Counter()
for f in glob.glob(out+'/*.ogg'):os.remove(f)
for f in sorted(glob.glob(raw+'/*_0.wav')):
    b=os.path.basename(f)[:-6];k=re.sub(r'\d+','',b)
    if b in skip:continue
    x,s=sf.read(f);e=np.sqrt(np.convolve(x**2,np.ones(720)/720,'same'));i=np.where(e>max(e.max()*.06,.004))[0];x=x[max(0,i[0]-600):min(len(x),i[-1]+2400)][:int(5.5*s)]
    n=int(.12*s);x[-n:]*=np.linspace(1,0,n);x/=abs(x).max()+1e-6;sf.write('/tmp/v.wav',x*.9,s)
    subprocess.run(['ffmpeg','-v','error','-y','-i','/tmp/v.wav','-af',f'asetrate={int(s*1.13)},aresample=32000,highpass=f=140,acompressor=threshold=-20dB:ratio=5:attack=4:release=90:makeup=6dB,alimiter=limit=0.95','-ac','1','-c:a','libvorbis','-q:a','2',f'{out}/{k}{C[k]}.ogg'],check=True);C[k]+=1
print(dict(C))
