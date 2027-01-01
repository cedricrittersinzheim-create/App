from pathlib import Path
import tempfile,subprocess,concurrent.futures,os,re
root=Path(__file__).resolve().parents[1]
g=os.environ.get('GODOT',str(Path.home()/'Drei-Reiche-M2-Test-20261228/Godot.app/Contents/MacOS/Godot'))
logs=root/'abnahme'
logs.mkdir(exist_ok=True)
def run(p):
 with tempfile.TemporaryDirectory() as d:
  game=Path(d)/'game'
  subprocess.run(['cp','-cR',root,game],check=True)
  uid='DR-Test-'+Path(d).name
  for f in ['project.godot','test_trackpad.gd']:
   q=game/f;q.write_text(q.read_text().replace('Drei-Reiche-Werkstatt',uid))
  try:
   r=subprocess.run([g,'--headless','--script',p.name,'--quit-after','500'],cwd=game,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,timeout=600)
   out=r.stdout.decode(errors='replace')
   ok=not r.returncode and not re.search('ERROR|Assertion failed',out) and ('PASS' in out or (p.stem=='test_m8_budget' and 'M8_BUDGET_CPU' in out))
  except subprocess.TimeoutExpired:out='TIMEOUT';ok=False
  (logs/(p.stem+'.log')).write_text(out)
  print(p.stem,('MEASURE' if p.stem=='test_m8_budget' else 'PASS') if ok else 'FAIL',flush=True)
  return ok
if __name__=='__main__':
 files=[p for p in sorted(root.glob('test*.gd')) if p.stem not in {'test_lan262','test_m25','test_m261','test_site261'}]
 with concurrent.futures.ThreadPoolExecutor(3) as pool:results=list(pool.map(run,files))
 raise SystemExit(0 if all(results) else 1)
