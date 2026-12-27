# Gives every picture under maps/*/art the same import settings as the rest of the game:
# compressed on the graphics chip, with smaller copies for the distance. Run, then: godot --headless --import
import glob,re
for p in glob.glob('maps/*/art/*.import'):
    s=open(p).read(); n=p[:-7]
    if n.endswith('.hdr'): k={'compress/mode':3,'mipmaps/generate':'false','process/size_limit':1024}
    elif n.endswith(('.jpg','.png')): k={'compress/mode':2,'mipmaps/generate':'true','compress/normal_map':1 if n.endswith('_n.jpg') or '_nor_gl' in n else 0}
    else: continue
    k['detect_3d/compress_to']=0
    for a,b in k.items(): s=re.sub('(?m)^'+re.escape(a)+'=.*$',f'{a}={b}',s)
    open(p,'w').write(s)
