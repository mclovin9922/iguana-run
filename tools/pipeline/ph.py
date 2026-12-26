import json,subprocess,sys,os
from concurrent.futures import ThreadPoolExecutor
def j(u): return json.loads(subprocess.run(['curl','-s','--retry','3',u],capture_output=True).stdout)
def dl(u,o):
    os.makedirs(os.path.dirname(o),exist_ok=True); subprocess.run(['curl','-sS','--retry','3','-o',o,u])
def one(a):
    kind,n=a.split(':'); f=j('https://api.polyhaven.com/files/'+n)
    if kind=='m':
        g=f['gltf']['1k']['gltf']; dl(g['url'],f'ph/{n}/{n}.gltf')
        for k,v in g['include'].items(): dl(v['url'],f'ph/{n}/{k}')
    elif kind=='t':
        for k in('Diffuse','nor_gl','arm','Rough','Displacement'):
            if k in f and '1k' in f[k]: dl(f[k]['1k']['jpg']['url'],f'ph/{n}/{k}.jpg')
    elif kind=='h': dl(f['hdri']['2k']['hdr']['url'],f'ph/{n}.hdr')
list(ThreadPoolExecutor(10).map(one,sys.argv[1:]))
