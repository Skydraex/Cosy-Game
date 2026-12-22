# Minimal in-place glTF binary (.glb) reader/writer for post-processing exported kit meshes (facecustom). numpy only.
import json,struct,numpy as np
class GLB:
    def __init__(s,p):
        b=open(p,'rb').read(); s.path=p
        jl=struct.unpack('<I',b[12:16])[0]; s.j=json.loads(b[20:20+jl]); s.bin=bytearray(b[20+jl+8:])
    def acc(s,i):
        a=s.j['accessors'][i]; bv=s.j['bufferViews'][a['bufferView']]
        n={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']]
        dt={5126:'<f4',5123:'<u2',5121:'u1',5125:'<u4'}[a['componentType']]
        off=bv.get('byteOffset',0)+a.get('byteOffset',0); st=bv.get('byteStride',0); isz=np.dtype(dt).itemsize*n
        if st and st!=isz:
            raw=np.frombuffer(bytes(s.bin),dtype='u1',count=st*a['count'],offset=off).reshape(a['count'],st)[:,:isz].copy()
            arr=raw.view(dt).reshape(a['count'],n)
        else: arr=np.frombuffer(bytes(s.bin),dtype=dt,count=a['count']*n,offset=off).reshape(a['count'],n)
        return arr.copy()
    def write(s,i,arr):
        a=s.j['accessors'][i]; bv=s.j['bufferViews'][a['bufferView']]
        n={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']]
        dt={5126:'<f4',5123:'<u2',5121:'u1',5125:'<u4'}[a['componentType']]
        off=bv.get('byteOffset',0)+a.get('byteOffset',0); st=bv.get('byteStride',0); isz=np.dtype(dt).itemsize*n
        arr=np.ascontiguousarray(arr.astype(dt).reshape(a['count'],n))
        assert not st or st==isz
        s.bin[off:off+arr.nbytes]=arr.tobytes()
        if a['type']=='VEC3' and 'min' in a: a['min']=arr.min(0).astype(float).tolist(); a['max']=arr.max(0).astype(float).tolist()
    def raw(s,bv,off,count,ctype,n):
        dt={5126:'<f4',5123:'<u2',5121:'u1',5125:'<u4'}[ctype]
        o=s.j['bufferViews'][bv].get('byteOffset',0)+off
        return np.frombuffer(bytes(s.bin),dtype=dt,count=count*n,offset=o).copy()
    def write_raw(s,bv,off,arr):
        o=s.j['bufferViews'][bv].get('byteOffset',0)+off
        b=np.ascontiguousarray(arr).tobytes(); s.bin[o:o+len(b)]=b
    def mesh(s,name): return [m for m in s.j['meshes'] if m['name']==name][0]
    def save(s,p=None):
        js=json.dumps(s.j,separators=(',',':')).encode(); js+=b' '*((4-len(js)%4)%4)
        bn=bytes(s.bin); bn+=b'\0'*((4-len(bn)%4)%4)
        tot=12+8+len(js)+8+len(bn)
        out=struct.pack('<III',0x46546C67,2,tot)+struct.pack('<I',len(js))+b'JSON'+js+struct.pack('<I',len(bn))+b'BIN\0'+bn
        open(p or s.path,'wb').write(out)
def boundary_loops(idx,P,tol=1e-5):
    # weld by position, return list of vertex-id arrays (welded ids) forming open edges
    key=np.round(P/tol).astype(np.int64); _,wid=np.unique(key,axis=0,return_inverse=True); wid=wid.reshape(-1)
    T=wid[idx.reshape(-1,3)]
    from collections import Counter
    E=Counter()
    for a,b,c in T:
        for u,v in ((a,b),(b,c),(c,a)): E[(min(u,v),max(u,v))]+=1
    edges=[e for e,c in E.items() if c==1]
    return wid,edges

def loop_of(edges, start):
    """Welded vertex ids of the boundary loop (connected open edges) containing welded id `start`."""
    adj={}
    for u,v in edges:
        adj.setdefault(u,[]).append(v); adj.setdefault(v,[]).append(u)
    seen={start}; st=[start]
    while st:
        x=st.pop()
        for y in adj.get(x,[]):
            if y not in seen: seen.add(y); st.append(y)
    return seen
