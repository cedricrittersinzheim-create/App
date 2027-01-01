"""Run both roles on loopback only, with isolated game data."""
from regression import *
import time
def pair(name):
 with tempfile.TemporaryDirectory() as d:
  game=Path(d)/'game'
  subprocess.run(['cp','-cR',root,game],check=True)
  uid='DR-Pair-'+Path(d).name
  cfg=game/'project.godot'
  cfg.write_text(cfg.read_text().replace('Drei-Reiche-Werkstatt',uid))
  net=game/'coop.gd'
  needle='if peer.create_server(PORT,1)!=OK:'
  assert needle in net.read_text()
  net.write_text(net.read_text().replace(needle,'peer.set_bind_ip("127.0.0.1")\n\t'+needle))
  code='m262-lan.txt' if name=='test_lan262' else 'm25-test.txt'
  control=Path.home()/'Library/Application Support'/uid/code
  cmd=[g,'--headless','--script',name+'.gd','--quit-after','3000','--']
  files=[logs/(name+'-'+role+'.log') for role in ['host','guest']]
  jobs=[]
  try:
   with files[0].open('w') as host,files[1].open('w') as guest:
    jobs.append(subprocess.Popen(cmd+['--host'],cwd=game,stdout=host,stderr=subprocess.STDOUT))
    for _ in range(600):
     if control.exists() and control.stat().st_size>0:break
     if jobs[0].poll()!=None:break
     time.sleep(.05)
    if not control.exists():return False
    jobs.append(subprocess.Popen(cmd,cwd=game,stdout=guest,stderr=subprocess.STDOUT))
    for job in jobs:job.wait(timeout=100)
  finally:
   for job in jobs:
    if job.poll() is None:job.terminate();job.wait()
  return all('PASS' in f.read_text() and 'ERROR' not in f.read_text() for f in files)
if __name__=='__main__':
 results=[]
 for name in ['test_m25','test_m261','test_site261','test_lan262']:
  result=pair(name);results.append(result)
  print(name,'PASS' if result else 'FAIL',flush=True)
 raise SystemExit(0 if all(results) else 1)
