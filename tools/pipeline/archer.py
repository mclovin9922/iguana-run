import json,struct,numpy as np,io
from PIL import Image
b=open('obj/glb/0de749.glb','rb').read();n=struct.unpack('<I',b[12:16])[0];j=json.loads(b[20:20+n]);B=b[28+n:]
CT={5121:'u1',5123:'<u2',5125:'<u4',5126:'<f4'};W={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}
def acc(i):
    a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];o=v.get('byteOffset',0)+a.get('byteOffset',0);w=W[a['type']];d=np.dtype(CT[a['componentType']]);st=v.get('byteStride',d.itemsize*w)
    r=np.lib.stride_tricks.as_strided(np.frombuffer(B,d,offset=o,count=((a['count']-1)*st)//d.itemsize+w),(a['count'],w),(st,d.itemsize));return r.copy()
def mat(nd):
    if 'matrix' in nd:return np.array(nd['matrix']).reshape(4,4).T
    M=np.eye(4);x,y,z,w=nd.get('rotation',[0,0,0,1]);R=np.array([[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],[2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],[2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]])
    M[:3,:3]=R*np.array(nd.get('scale',[1,1,1]));M[:3,3]=nd.get('translation',[0,0,0]);return M
G={}
def walk(i,M):
    nd=j['nodes'][i];M=M@mat(nd)
    if 'mesh' in nd:
        for p in j['meshes'][nd['mesh']]['primitives']:
            m=p['material']
            if m==5:continue
            A=p['attributes'];P=acc(A['POSITION'])@M[:3,:3].T+M[:3,3];N=acc(A['NORMAL'])@np.linalg.inv(M[:3,:3]);N/=np.linalg.norm(N,axis=1,keepdims=True)+1e-9
            I=acc(p['indices']).ravel().reshape(-1,3).astype(int);r=np.hypot(P[:,0],P[:,2]);
            if m==4:I=I[(P[I][:,:,1].min(1)>.75)]
            G.setdefault(3 if False else m,[]).append((P,N,acc(A['TEXCOORD_0']),I));print(j['meshes'][nd['mesh']]['name'],P.min(0).round(2),P.max(0).round(2),len(I))
    for c in nd.get('children',[]):walk(c,M)
for r in j['scenes'][0]['nodes']:walk(r,np.eye(4))
out=bytearray();bv=[];ac=[];im=[];tx=[];mt=[];pr=[]
def add(by,t=None):
    while len(out)%4:out.append(0)
    bv.append({'buffer':0,'byteOffset':len(out),'byteLength':len(by),**({'target':t} if t else {})});out.extend(by);return len(bv)-1
def img(i,sz):
    v=j['bufferViews'][j['images'][i]['bufferView']];q=Image.open(io.BytesIO(B[v.get('byteOffset',0):v.get('byteOffset',0)+v['byteLength']])).convert('RGB').resize((sz,sz),Image.LANCZOS);f=io.BytesIO();q.save(f,'JPEG',quality=88);im.append({'bufferView':add(f.getvalue()),'mimeType':'image/jpeg','name':f'a{i}'});tx.append({'source':len(im)-1});return len(tx)-1
allP=np.vstack([g[0] for m in(0,1,2) for g in G[m]]);c=[(allP[:,0].min()+allP[:,0].max())/2,allP[:,1].min(),(allP[:,2].min()+allP[:,2].max())/2];H=np.ptp(allP[:,1]);print('body',allP.min(0),allP.max(0))
for m in sorted(G):
    P=[];N=[];U=[];I=[];o=0
    for p,nn,u,ii in G[m]:P.append(p);N.append(nn);U.append(u);I.append(ii+o);o+=len(p)
    P=(np.vstack(P)-c)/H;N=np.vstack(N);U=np.vstack(U);I=np.vstack(I)
    us=np.unique(I);re=np.full(len(P),-1);re[us]=np.arange(len(us));P,N,U,I=P[us].astype('<f4'),N[us].astype('<f4'),U[us].astype('<f4'),re[I].astype('<u4')
    at={}
    for k,a,t in(('POSITION',P,'VEC3'),('NORMAL',N,'VEC3'),('TEXCOORD_0',U,'VEC2')):
        ac.append({'bufferView':add(a.tobytes(),34962),'componentType':5126,'count':len(a),'type':t,**({'min':a.min(0).tolist(),'max':a.max(0).tolist()} if k=='POSITION' else {})});at[k]=len(ac)-1
    ac.append({'bufferView':add(I.tobytes(),34963),'componentType':5125,'count':I.size,'type':'SCALAR'})
    s=j['materials'][m];q=s['pbrMetallicRoughness'];sz=512 if m in(3,4,6) else 1024;src=lambda t:j['textures'][t['index']]['source']
    d={'name':s['name'],'pbrMetallicRoughness':{'baseColorTexture':{'index':img(src(q['baseColorTexture']),sz)},'metallicRoughnessTexture':{'index':img(src(q['metallicRoughnessTexture']),sz//2)}}}
    if s.get('normalTexture'):d['normalTexture']={'index':img(src(s['normalTexture']),sz)}
    mt.append(d);pr.append({'attributes':at,'indices':len(ac)-1,'material':len(mt)-1});print(m,len(P),I.size//3)
while len(out)%4:out.append(0)
J={'asset':{'version':'2.0'},'scene':0,'scenes':[{'nodes':[0]}],'nodes':[{'mesh':0,'name':'archer'}],'meshes':[{'primitives':pr,'name':'archer'}],'materials':mt,'textures':tx,'images':im,'accessors':ac,'bufferViews':bv,'buffers':[{'byteLength':len(out)}]}
t=json.dumps(J).encode();t+=b' '*(-len(t)%4)
import os;os.makedirs('/home/user/iguana-run/assets/people',exist_ok=True)
open('/home/user/iguana-run/assets/people/archer.glb','wb').write(struct.pack('<III',0x46546C67,2,28+len(t)+len(out))+struct.pack('<II',len(t),0x4E4F534A)+t+struct.pack('<II',len(out),0x4E4942)+out)
print(len(out)/1e6,'MB')
