import json,struct,sys,io,numpy as np
from PIL import Image
Image.MAX_IMAGE_PIXELS=None
CT={5121:'u1',5123:'<u2',5125:'<u4',5126:'<f4'};NC={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}
def load(f):
    b=open(f,'rb').read();n=struct.unpack('<I',b[12:16])[0];J=json.loads(b[20:20+n]);B=memoryview(b)[28+n:]
    def acc(i):
        a=J['accessors'][i];v=J['bufferViews'][a['bufferView']];o=v.get('byteOffset',0)+a.get('byteOffset',0);c=NC[a['type']];d=np.dtype(CT[a['componentType']]);st=v.get('byteStride',0)
        if st and st!=d.itemsize*c:return np.ndarray((a['count'],c),d,B,o,(st,d.itemsize)).copy()
        return np.frombuffer(B,d,a['count']*c,o).reshape(-1,c)
    P=[];N=[];U=[];T=[];k=0
    for m in J['meshes']:
        for p in m['primitives']:
            q=p['attributes'];x=acc(q['POSITION']);t=acc(p['indices']).reshape(-1,3).astype('i4')
            P.append(x);N.append(acc(q['NORMAL']));U.append(acc(q['TEXCOORD_0']));T.append(t+k);k+=len(x)
    im=J['images'][0];v=J['bufferViews'][im['bufferView']];img=Image.open(io.BytesIO(bytes(B[v.get('byteOffset',0):v.get('byteOffset',0)+v['byteLength']]))).convert('RGB')
    P,N,U,T=map(np.concatenate,(P,N,U,T));M=J['nodes'][0].get('matrix')
    if M:M=np.array(M).reshape(4,4).T;P=P@M[:3,:3].T+M[:3,3];N=N@M[:3,:3].T
    return P,N,U,T,img
def splat(P,N,col,R,sz=(900,520)):
    q=P@R.T;n=N@R.T;lo,hi=q[:,:2].min(0),q[:,:2].max(0);s=min((sz[0]-20)/(hi[0]-lo[0]),(sz[1]-20)/(hi[1]-lo[1]))
    x=((q[:,0]-(lo[0]+hi[0])/2)*s+sz[0]/2).astype(int);y=(-(q[:,1]-(lo[1]+hi[1])/2)*s+sz[1]/2).astype(int)
    o=np.argsort(q[:,2]);im=np.full((sz[1],sz[0],3),150.);sh=np.clip(n@np.array([.4,.6,.7]),0,1)*.8+.35
    for dx in(0,1):
        for dy in(0,1):im[np.clip(y[o]+dy,0,sz[1]-1),np.clip(x[o]+dx,0,sz[0]-1)]=(col*sh[:,None])[o]
    return np.clip(im,0,255).astype('u1')
if __name__=='__main__':
    rows=[]
    for f in sys.argv[1:]:
        P,N,U,T,img=load(f);print(f,len(P),len(T),img.size,P.min(0),P.max(0))
        c=P.mean(0);w,E=np.linalg.eigh(np.cov((P-c)[::50].T));A=E[:,::-1].T;A[2]=np.cross(A[0],A[1])   # rows: long, mid, short
        a=np.asarray(img);col=a[np.clip((U[:,1]%1*a.shape[0]).astype(int),0,a.shape[0]-1),np.clip((U[:,0]%1*a.shape[1]).astype(int),0,a.shape[1]-1)].astype(float)
        i=np.random.default_rng(0).permutation(T.ravel())[:900000];
        q=(P-c)@A.T;n=N@A.T
        v=[np.array(r,float) for r in([[1,0,0],[0,1,0],[0,0,1]],[[1,0,0],[0,0,1],[0,-1,0]],[[1,0,0],[0,0,-1],[0,1,0]])]
        rows.append(np.hstack([splat(q,n,col,r,(760,430)) for r in v]))
    Image.fromarray(np.vstack(rows)).save('ig/view.jpg',quality=85)
