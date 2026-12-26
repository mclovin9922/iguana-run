# Drops the roughness map from rock .glb files: shaders/rock.gdshader never reads it. usage: strip_rough.py a.glb ...
import json, struct, sys
for p in sys.argv[1:]:
    b = open(p, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; j = json.loads(b[20:20+n]); d = b[28+n:]
    for m in j['materials']:
        q = m.get('pbrMetallicRoughness', {}); q.pop('metallicRoughnessTexture', None); q['metallicFactor'] = 0; q['roughnessFactor'] = .9; m.pop('occlusionTexture', None)
    refs = [t for m in j['materials'] for t in [m.get('normalTexture'), m.get('pbrMetallicRoughness', {}).get('baseColorTexture')] if t]
    tex = []; img = []
    for t in refs:
        o = dict(j['textures'][t['index']]); i = j['images'][o['source']]
        if i not in img: img.append(i)
        o['source'] = img.index(i)
        if o not in tex: tex.append(o)
        t['index'] = tex.index(o)
    j['textures'] = tex; j['images'] = img; out = bytearray(); keep = {}
    def move(k):
        if k not in keep:
            while len(out) % 4: out.append(0)
            v = dict(j['bufferViews'][k]); s = v.get('byteOffset', 0); v['byteOffset'] = len(out); out.extend(d[s:s+v['byteLength']]); keep[k] = (len(keep), v)
        return keep[k][0]
    assert not j.get('extensionsRequired') or 'EXT_meshopt_compression' not in j['extensionsRequired'], p
    for a in j['accessors']: a['bufferView'] = move(a['bufferView'])
    for i in img: i['bufferView'] = move(i['bufferView'])
    j['bufferViews'] = [v for _, v in keep.values()]
    while len(out) % 4: out.append(0)
    j['buffers'] = [{'byteLength': len(out)}]; t = json.dumps(j, separators=(',', ':')).encode(); t += b' ' * (-len(t) % 4)
    open(p, 'wb').write(struct.pack('<4sII', b'glTF', 2, 28 + len(t) + len(out)) + struct.pack('<I4s', len(t), b'JSON') + t + struct.pack('<I4s', len(out), b'BIN\0') + bytes(out)); print(p, len(b), '->', 28 + len(t) + len(out))
