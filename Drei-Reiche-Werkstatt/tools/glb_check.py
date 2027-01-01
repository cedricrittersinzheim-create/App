"""Static checks on embedded, uncompressed GLB 2.0 deliveries."""
from pathlib import Path
import math,struct,json,collections,sys
root=Path(__file__).resolve().parents[1]
def inspect(path):
 raw=path.read_bytes()
 magic,ver,n,j,tag=struct.unpack_from('<4s4I',raw)
 if (magic,ver,n,tag)!=(b'glTF',2,len(raw),0x4e4f534a):raise ValueError('GLB header')
 g=json.loads(raw[20:20+j])
 buf=memoryview(raw)[28+j:]
 if any('uri' in v for k in ('buffers','images') for v in g.get(k,[])):raise ValueError('external')
 def attr(idx):
  a=g['accessors'][idx];v=g['bufferViews'][a['bufferView']]
  typ='<'+{'SCALAR':'','VEC2':'2','VEC3':'3','VEC4':'4'}[a['type']]+{5126:'f',5125:'I',5123:'H',5121:'B'}[a['componentType']]
  start=v.get('byteOffset',0)+a.get('byteOffset',0);stride=v.get('byteStride',struct.calcsize(typ))
  if a['count']*struct.calcsize(typ)>len(buf):raise ValueError('bounds')
  return [struct.unpack_from(typ,buf,start+i*stride) for i in range(a['count'])]
 issues=set();tri=0;px=0
 for image in g.get('images',[]):
  v=g['bufferViews'][image['bufferView']];o=v.get('byteOffset',0)
  if bytes(buf[o:o+8])==b'\x89PNG\r\n\x1a\n':px=max(px,*struct.unpack_from('>II',buf,o+16))
  else:issues.add('texture_format')
 if px>4096:issues.add('resolution')
 for node in g['nodes']:
  if node.get('scale',[1]*3)!=[1]*3 or node.get('rotation',[0,0,0,1])!=[0,0,0,1] or 'matrix' in node:issues.add('transform')
 if not any(n.get('name','').endswith('LOD1') for n in g['nodes']):issues.add('no_explicit_LOD1')
 for mesh in g['meshes']:
  seen=set()
  for p in mesh['primitives']:
   a=p['attributes'];vs=attr(a['POSITION'])
   if not all(math.isfinite(x) for v in vs for x in v):issues.add('coordinates')
   if 'NORMAL' not in a or any(not .98<sum(t*t for t in v)<1.02 for v in attr(a['NORMAL'])):issues.add('normals')
   uv=attr(a['TEXCOORD_0']) if 'TEXCOORD_0' in a else []
   if len(uv)!=len(vs) or not all(math.isfinite(x) for v in uv for x in v):issues.add('uv')
   ids=[r[0] for r in attr(p['indices'])] if 'indices' in p else list(range(len(vs)))
   if p.get('mode',4)!=4 or len(ids)%3:raise ValueError('topology')
   tri+=len(ids)//3
   for i in range(0,len(ids),3):
    ii=ids[i:i+3];face=tuple(sorted(vs[k] for k in ii))
    if face in seen:issues.add('duplicate')
    seen.add(face)
    if len(set(face))<3:issues.add('degenerate')
    if uv:
     (x,y),(u,v),(q,r)=[uv[k] for k in ii]
     if abs((u-x)*(r-y)-(v-y)*(q-x))<1e-10:issues.add('uv_area')
   m=g['materials'][p['material']] if 'material' in p else {}
   pbr=m.get('pbrMetallicRoughness',{})
   for key in ('baseColorTexture','metallicRoughnessTexture','normalTexture','occlusionTexture'):
    if key not in m and key not in pbr:issues.add(key)
 if tri>30000:issues.add('triangles')
 return dict(triangles=tri,max_png=px,issues=sorted(issues))
if __name__=='__main__':
 report={}
 for path in sorted(root.glob('assets_m8/*/*.glb')):
  try:report[str(path.relative_to(root))]=inspect(path)
  except Exception as e:report[str(path.relative_to(root))]={'issues':['invalid '+str(e)]}
 expected={x['path'] for x in json.loads((root/'building_manifest.json').read_text())}
 if set(report)!=expected:raise SystemExit('Manifest und GLBs weichen ab')
 (root/'abnahme/geometry.json').write_text(json.dumps(report,indent=2))
 print(len(report),sum(x.get('triangles',0) for x in report.values()),max(x.get('max_png',0) for x in report.values()))
 print(collections.Counter(i for v in report.values() for i in v['issues']))
 other={}
 for path in root.rglob('*.glb'):
  if '.godot' in path.parts or path.is_relative_to(root/'assets_m8'):continue
  try:other[str(path.relative_to(root))]=inspect(path)
  except Exception as e:other[str(path.relative_to(root))]={'issues':['invalid '+str(e)]}
 (root/'abnahme/other-glbs.json').write_text(json.dumps(other,indent=2))
 print('Additional GLBs',len(other),collections.Counter(i for v in other.values() for i in v['issues']))
 for v in report.values():
  if any(i.startswith('invalid') or i in {'normals','transform','coordinates','uv','uv_area','duplicate','degenerate','resolution','triangles'} for i in v['issues']):sys.exit(1)
 if '--strict' in sys.argv and any(v['issues'] for v in list(report.values())+list(other.values())):sys.exit(1)
