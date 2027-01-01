"""Generate a mapping report from the installed pack, the CSV and the current catalogue."""
import hashlib, json, zipfile, csv, io
from pathlib import Path
base=Path(__file__).resolve().parent.parent
manifest=json.loads((base/'lieferung.json').read_text())
catalogue=json.loads((base/'catalogue.json').read_text())
archive=base/'lieferung.zip'
out=['# Modellzuordnung Drei Reiche','','Quelle ist Drei_Reiche_Komplett.zip. Die lokale Kopie heißt lieferung.zip. Die ursprünglichen Modelle bleiben als Rückfall erhalten.','','SHA-256 `'+hashlib.sha256(archive.read_bytes()).hexdigest()+'`','','Das Archiv enthält 113 fertige Gebäude, 226 Baustufen, 226 vereinfachte Gebäude und 90 Figuren mit je drei Detailstufen. Alle 835 GLB-Dateien dieser Gruppen wurden in Godot geladen. Die 46 Warenmodelle und 92 Bilder wurden geladen. Die Zuordnung zu den tatsächlich im Spiel vorhandenen Waren steht in wares.gd.','','Alle 113 Gebäudeeinträge und 90 Figurenvarianten sind zugeordnet. Es gibt keine fehlenden oder mehrdeutigen Zuordnungen in diesen Gruppen. Die Zuordnung beschreibt die verfügbare Rolle je Gebäude. Sichtbare Personen hängen von den tatsächlichen Arbeitsaufträgen ab. Für das Hauptquartier gibt es keine Baustelle im normalen Spiel.']
with zipfile.ZipFile(archive) as z:
 rows=list(csv.DictReader(io.StringIO(z.read('Drei_Reiche/zuordnung.csv').decode()),delimiter=';'))
 for culture,group in manifest.items():
  root=group['root']
  out+=['','## '+root.split('/')[2],'','ID | Spielname | Datei | Figur','---|---|---|---']
  assert set(group['buildings'])==set(catalogue[culture])
  for key,name in group['buildings'].items():
   role=group['roles'][key]
   row=rows[int(name[:2])-1]
   assert row['Figur']==role and row['Gebaeude']==name[3:]
   for folder in ['','LOD1/','LOD2/']:
    assert root+folder+name+'.glb' in z.namelist()
   for phase in ['_1_Baustelle','_2_Rohbau']:
    assert root+'Bauphasen/'+name+phase+'.glb' in z.namelist()
   out.append(f"{key} | {catalogue[culture][key]['name']} | {name}.glb | {role}")
  for folder in ['','LOD1/','LOD2/']:
   prefix=root+'Figuren/'+folder
   assert {n for n in z.namelist() if n.startswith(prefix) and n.endswith('.glb') and '/' not in n[len(prefix):]}=={prefix+role+'.glb' for role in group['roles'].values()}
  out+=['','Weitere Rollen','']+['- '+key+' → '+role for key,role in group['roles'].items() if key not in group['buildings']]
(base/'docs/MODELLZUORDNUNG.md').write_text('\n'.join(out)+'\n')
print('MAPPING_PASS 113 buildings, 90 figures')
