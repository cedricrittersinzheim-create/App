"""Offline gate for new static GLBs. Only checks owned, local files."""
from glb_check import *
def verify(file,item):
 check=inspect(file)
 issues=set(check['issues'])
 # Engine generates LODs from the base mesh. Confirm those on import.
 issues.discard('no_explicit_LOD1')
 raw=file.read_bytes()
 if len(raw)>33554432:issues.add('32 MiB')
 g=json.loads(raw[20:20+struct.unpack_from('<I',raw,12)[0]])
 if g.get('cameras') or 'KHR_lights_punctual' in g.get('extensions',{}):issues.add('lights/cameras')
 if g.get('animations'):issues.add('check animation separately')
 def walk(idx,parent,stack):
  if idx in stack:raise ValueError('cycle')
  node=g['nodes'][idx]
  origin=[a+b for a,b in zip(parent,node.get('translation',[0]*3))]
  if 'mesh' in node:
   for p in g['meshes'][node['mesh']]['primitives']:
    pos=g['accessors'][p['attributes']['POSITION']]
    for key in ['min','max']:yield [a+b for a,b in zip(origin,pos[key])]
  for child in node.get('children',[]):yield from walk(child,origin,stack|{idx})
 pts=[pt for n in g['scenes'][g.get('scene',0)]['nodes'] for pt in walk(n,[0]*3,set())]
 if not pts:raise ValueError('no vertices')
 for i,coords in enumerate(zip(*pts)):
  if abs(min(coords) if i==1 else (min(coords)+max(coords))/2)>.01:issues.add('pivot')
  if abs(max(coords)-min(coords)-item['target_m'][i])>.02:issues.add('size')
 for material in g.get('materials',[]):
  pbr=material.get('pbrMetallicRoughness',{})
  def image(key):
   tex=pbr.get(key,material.get(key))
   if tex:return g['textures'][tex['index']]['source']
  if image('baseColorTexture') is not None and image('baseColorTexture') in [image(t) for t in ('metallicRoughnessTexture','normalTexture','occlusionTexture')]:issues.add('sRGB/data conflict')
 return sorted(issues)
if __name__=='__main__':
 folder=Path(sys.argv[1]).resolve()
 items={i['id']:i for i in json.loads((root/'building_manifest.json').read_text())}
 pkg=json.loads((folder/'paket.json').read_text())
 assert pkg.get('format')==1 and str(pkg.get('source','')).strip()
 count=0;bad=0
 for key,file in pkg['assets'].items():
  if not key.startswith('building/'):continue
  count+=1
  try:
   path=folder/file
   if Path(file).name!=file or path.is_symlink() or path.suffix.lower()!='.glb':raise ValueError('file')
   errors=verify(path,items[key])
  except Exception as e:errors=[repr(e)]
  print(key,errors or 'OK')
  if errors:bad+=1
 if bad or not count:raise SystemExit(1)
