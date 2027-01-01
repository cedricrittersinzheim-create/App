from economy import *
import sys
entries=data('building_manifest')
active={(c,k) for c,a in catalog.items() for k,d in a.items() if d['enabled']}
assert len(entries)==len(active)==len({(a['culture'],a['role']) for a in entries})
lines=['# Gebäude · Lieferliste für Ubisoft','','**Einbau erst nach schriftlicher Nutzungsfreigabe.** Keine Dateien aus Originalspielen extrahieren. Die folgenden Grenzen sind Projektvorgaben für neue Lieferungen. Maße sind aus den aktiven Platzhaltern und dem Spielfeld abgeleitet und keine historischen Originalmaße.','',
'Einheit 1 m. Godot +Y oben und +Z Eingang. Ursprung unten mittig, Skalierung eins, Rotation angewendet. GLB 2.0 mit eingebetteten Daten. Keine Kameras oder Lichtquellen. Dreiecksgrenzen gelten pro Modell. LOD1 wird durch die Godot-Importpipeline oder eine vereinfachte Lieferung geprüft. Für Laufzeitpakete keine gleichzeitig sichtbaren LOD-Kopien einbetten.',
'','PBR bedeutet Base Color in sRGB ohne Licht oder Schatten, Normal in OpenGL +Y, Roughness, Metallic und AO linear. ORM verwendet R für AO, G für Rauheit und B für Metall. PNG bis 4096 Pixel je Achse. UV0 und normalisierte Normalen erforderlich.','',
'Die vier Bauphasen werden separat vom Spiel dargestellt. Die Punkte Entrance, Work und Storage stehen in Metern im lokalen Gebäuderaum. Der Fahnenanschluss liegt im Hexraster bei (0, Tiefe) relativ zum Bauursprung vor Drehung. Die Einpassung erfolgt proportional.','',
'ID | Name und Funktion | Felder | Zielmaß B × H × T in m | Eingang / Arbeit / Lager | Bauphasen | Bewegliche Knoten | Maps | Dreiecke und LOD | Format und Datei',
'---|---|---|---|---|---|---|---|---|---']
phases=[p['name'] for p in data('DATADAV/construction')['phases']]
pack={'format':1,'active':False,'name':'Gebäudepaket','source':'','assets':{}}
for a in entries:
 c,k=a['culture'],a['role']
 assert (c,k) in active and (root/a['path']).is_file()
 d=catalog[c][k];x,z=d['size']
 w=round(x*.84,4);t=round(z*.82,4);h=round(min(w/a['width'],t/a['depth'])*a['height'],4)
 key=f'building/{c}/{k}';file=f'{c}_{k}.glb'
 points={'Entrance':[0,0,t/2],'Work':[round(-w*.27,4),0,round(t*.35,4)],'Storage':[round(w*.27,4),0,round(t*.35,4)]}
 anim=', '.join(a.get('moving_nodes',[])) or 'statisch'
 a.update(id=key,name=d['name'],size=d['size'],target_m=[w,h,t],points=points,delivery=file,triangle_limit=30000,lod1_target=10000)
 pack['assets'][key]=file
 lines.append(' | '.join([key,d['name']+' · '+d['description'].replace('|','/'),f'{x} × {z}',f'{w} × {h} × {t}',' / '.join(map(str,points.values())),', '.join(phases),anim,'PBR','LOD0 ≤ 30000, LOD1 Ziel ≤ 10000','GLB · '+file]))
lines+=['','## Paket aktivieren','','Die Beispielvorlage paket.example.json nach user://Werkstatt/paket.json kopieren. Nur gelieferte IDs unter assets belassen. Herkunft in source und active auf true setzen. Dateinamen ohne Unterordner verwenden. Dateien unter 32 MiB halten. Spiel neu starten. Ohne Paket bleiben die eigenen Modelle aktiv.']
for name,body in [('building_manifest.json',json.dumps(entries,indent=2,ensure_ascii=False)),('docs/paket.example.json',json.dumps(pack,indent=2,ensure_ascii=False)),('docs/GEBAEUDE_LIEFERLISTE.md','\n'.join(lines))]:
 path=root/name
 if '--check' in sys.argv:assert path.read_text()==body+'\n',name
 else:path.write_text(body+'\n')
print('DELIVERY_PASS',len(entries))
