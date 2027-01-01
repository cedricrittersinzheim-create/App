from glb_check import *
import hashlib
def center(file):
 raw=file.read_bytes();j=struct.unpack_from('<I',raw,12)[0]
 g=json.loads(raw[20:20+j]);binpart=raw[20+j:]
 assert len(g['scenes'])==1 and not g.get('animations')
 points=[]
 def visit(idx,parent):
  n=g['nodes'][idx]
  assert 'matrix' not in n and n.get('rotation',[0,0,0,1])==[0,0,0,1] and n.get('scale',[1]*3)==[1]*3
  pos=[a+b for a,b in zip(parent,n.get('translation',[0]*3))]
  if 'mesh' in n:
   for p in g['meshes'][n['mesh']]['primitives']:
    a=g['accessors'][p['attributes']['POSITION']]
    for key in ['min','max']:points.append([b+c for b,c in zip(a[key],pos)])
  for child in n.get('children',[]):visit(child,pos)
 for node in g['scenes'][0]['nodes']:visit(node,[0]*3)
 offset=[min(values) if i==1 else (min(values)+max(values))/2 for i,values in enumerate(zip(*points))]
 if max(map(abs,offset))<.00001:return
 for idx in g['scenes'][0]['nodes']:
  n=g['nodes'][idx];n['translation']=[x-y for x,y in zip(n.get('translation',[0]*3),offset)]
 js=json.dumps(g,separators=(',',':')).encode();js+=b' '*(-len(js)%4)
 file.write_bytes(struct.pack('<4s4I',b'glTF',2,20+len(js)+len(binpart),len(js),0x4e4f534a)+js+binpart)
if __name__=='__main__':
 base=Path(sys.argv[1]).resolve();path=base/'building_manifest.json'
 entries=json.loads(path.read_text())
 for entry in entries:
  file=base/entry['path'];center(file)
  entry['sha256']=hashlib.sha256(file.read_bytes()).hexdigest()
 path.write_text(json.dumps(entries,indent=2,ensure_ascii=False)+'\n')
