"""Repair indexed static primitives, keeping material slots and authored UVs."""
from glb_check import *
def repair(file):
 raw=file.read_bytes()
 j=struct.unpack_from('<I',raw,12)[0]
 g=json.loads(raw[20:20+j]);buf=bytearray(raw[28+j:])
 def read(idx):
  a=g['accessors'][idx];v=g['bufferViews'][a['bufferView']]
  typ='<'+{'SCALAR':'','VEC2':'2','VEC3':'3','VEC4':'4'}[a['type']]+{5126:'f',5125:'I',5123:'H',5121:'B'}[a['componentType']]
  start=v.get('byteOffset',0)+a.get('byteOffset',0);stride=v.get('byteStride',struct.calcsize(typ))
  return [struct.unpack_from(typ,buf,start+i*stride) for i in range(a['count'])]
 def add(values,idx=False):
  size=len(values[0]);f=struct.Struct('<'+str(size)+('I' if idx else 'f'))
  buf.extend(bytes(-len(buf)%4))
  v={'buffer':0,'byteOffset':len(buf),'byteLength':len(values)*f.size,'target':34963 if idx else 34962}
  for row in values:buf.extend(f.pack(*row))
  g['bufferViews'].append(v)
  g['accessors'].append(dict(bufferView=len(g['bufferViews'])-1,componentType=5125 if idx else 5126,count=len(values),type='SCALAR' if idx else 'VEC'+str(size),min=list(map(min,zip(*values))),max=list(map(max,zip(*values)))))
  return len(g['accessors'])-1
 changed=False
 for mesh in g['meshes']:
  seen=set()
  for p in mesh['primitives']:
   a=p['attributes'];arr={k:read(i) for k,i in a.items()}
   vs=arr['POSITION'];uv=arr.get('TEXCOORD_0')
   ids=[r[0] for r in read(p['indices'])]
   out=[];extra=[];fix=False
   for i in range(0,len(ids),3):
    ii=ids[i:i+3];face=tuple(sorted(vs[k] for k in ii))
    l,b,c=[vs[k] for k in ii]
    u=[x-y for x,y in zip(b,l)];v=[x-y for x,y in zip(c,l)]
    cross=[u[t-2]*v[t-1]-v[t-2]*u[t-1] for t in range(3)]
    if face in seen or max(map(abs,cross))<1e-12:fix=True;continue
    seen.add(face)
    if uv:
     (x,y),(r,s),(q,w)=[uv[k] for k in ii]
     if abs((r-x)*(w-y)-(s-y)*(q-x))>=1e-10:out.extend(ii);continue
    fix=True
    # Planar mapping on the dominant face plane. Split corners only at UV seams.
    plane=max(range(3),key=lambda t:abs(cross[t]))
    for k in ii:
     t=tuple(vs[k][d] for d in range(3) if d!=plane)
     extra.append((k,t))
     out.append(len(vs)+len(extra)-1)
   if not fix:continue
   if not out:raise ValueError((file,mesh.get('name')))
   changed=True
   if extra:
    attrs={};table={};indices=[]
    for ix in out:
     k,t=(ix,uv[ix]) if ix<len(vs) else extra[ix-len(vs)]
     key=(k,t)
     if key not in table:table[key]=len(table)
     indices.append(table[key])
    for key,vals in arr.items():
     if key not in ('TEXCOORD_0','TANGENT'):attrs[key]=add([vals[k] for k,t in table])
    attrs['TEXCOORD_0']=add([t for k,t in table])
    p['attributes']=attrs
    out=indices
   p['indices']=add([(x,) for x in out],True)
 if not changed:return
 g['buffers'][0]['byteLength']=len(buf)
 js=json.dumps(g,separators=(',',':')).encode();js+=b' '*(-len(js)%4)
 data=struct.pack('<4s4I',b'glTF',2,28+len(js)+len(buf),len(js),0x4e4f534a)+js+struct.pack('<I4s',len(buf),b'BIN\0')+buf
 temp=file.with_suffix('.tmp')
 temp.write_bytes(data)
 report=inspect(temp)
 if set(report['issues']) & {'uv_area','duplicate','degenerate','uv','normals'}:raise ValueError((file,report))
 temp.replace(file)
if __name__=='__main__':
 import hashlib
 base=Path(sys.argv[1]).resolve()
 entries=json.loads((base/'building_manifest.json').read_text())
 for entry in entries:
  file=base/entry['path']
  repair(file)
  entry['sha256']=hashlib.sha256(file.read_bytes()).hexdigest()
  entry['triangles']=inspect(file)['triangles']
 (base/'building_manifest.json').write_text(json.dumps(entries,indent=2,ensure_ascii=False)+'\n')
 print('REPAIR_PASS',len(entries))
