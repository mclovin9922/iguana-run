# GDScript hangs an else on the last one-line if of the row above it, whatever the indentation:
#     if a: x; if b: y
#     else: z            <- runs when a is true and b is false
# Lists every place that could be caught out. No output is good.
import glob,re,sys
bad=0
for p in glob.glob('**/*.gd',recursive=True):
    L=open(p).read().split('\n')
    for i in range(len(L)-1):
        a=re.sub(r'"(\\.|[^"\\])*"','""',L[i]).split('#')[0]; b=L[i+1]; n=len(a)-len(a.lstrip('\t'))
        if not re.match(r'\t{%d}(else|elif)\b'%n,b): continue
        if len(re.findall(r'(?:^\t*|[:;] )(?:el)?if (?=.*: ?\S)',a))>1: print(f'{p}:{i+1}',a.strip()[:140]); bad+=1
sys.exit(bad>0)
