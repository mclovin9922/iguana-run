#!/usr/bin/env python3
"""Splits build/web/index.pck so a browser fetches only the textures its graphics chip can use.
index.pck holds everything shared plus the directory; index.s3tc.pck (desktop) and index.etc2.pck
(phones) both sit straight after it, and the page joins one of them on. Run after every web export."""
import json, struct
from pathlib import Path
d = Path(__file__).resolve().parent.parent / 'build/web'
b = (d / 'index.pck').read_bytes()
assert b[:4] == b'GDPC' and struct.unpack('<I', b[4:8])[0] in (3, 4), 'unknown pack format'
base, at = struct.unpack('<QQ', b[24:40]); n, = struct.unpack('<I', b[at:at+4]); p = at + 4; files = []
for _ in range(n):
    l, = struct.unpack('<I', b[p:p+4]); o, s = struct.unpack('<QQ', b[p+4+l:p+20+l])
    k = 's3tc' if b'.s3tc.' in b[p+4:p+4+l] else 'etc2' if b'.etc2.' in b[p+4:p+4+l] else ''
    files.append([k, p + 4 + l, o, s]); p += 40 + l
dirn = bytearray(b[at:p]); out = {'': bytearray(b[:base]), 's3tc': bytearray(), 'etc2': bytearray()}; pos = []
def pad(x): x.extend(b'\0' * (-len(x) % 32))
for k, q, o, s in files:
    pad(out[k]); pos.append(len(out[k])); out[k] += b[base+o:base+o+s]
pad(out['']); dir_at = len(out['']); end = dir_at + len(dirn); end += -end % 32
for (k, q, o, s), w in zip(files, pos): struct.pack_into('<Q', dirn, q - at, (w + end if k else w) - base)
out[''] += dirn; pad(out['']); assert len(out['']) == end
struct.pack_into('<Q', out[''], 32, dir_at)
(d / 'index.pck').write_bytes(out[''])
for k in ('s3tc', 'etc2'): (d / f'index.{k}.pck').write_bytes(out[k])
size = {'pck': end, 's3tc': len(out['s3tc']), 'etc2': len(out['etc2']), 'wasm': (d / 'index.wasm').stat().st_size}
h = d / 'index.html'; t = h.read_text(); assert '/*SIZES*/null' in t; h.write_text(t.replace('/*SIZES*/null', json.dumps(size))); print(size)
for x in d.iterdir(): assert x.stat().st_size <= 33554432, f'{x.name} is over the 32 MB a file limit'
