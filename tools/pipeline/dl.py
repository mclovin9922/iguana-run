import json,gzip,sys,subprocess
from concurrent.futures import ThreadPoolExecutor
p=json.load(gzip.open('paths.json.gz'))
ids=[a for a in sys.argv[1:]]
def g(i):
    u=[k for k in p if k.startswith(i)][0]
    subprocess.run(['curl','-sSL','--retry','3','-m','200','-o',f'glb/{i[:6]}.glb','https://huggingface.co/datasets/allenai/objaverse/resolve/main/'+p[u]])
list(ThreadPoolExecutor(8).map(g,ids))
