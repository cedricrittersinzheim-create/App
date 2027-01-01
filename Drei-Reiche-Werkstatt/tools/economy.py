import json,pathlib
root=pathlib.Path(__file__).resolve().parents[1]
def data(path):return json.loads((root/(path+'.json')).read_text())
industry=data('DATADAV/industry')
catalog=data('catalogue')
def available(c):
 return {**industry['start'],**industry['regional'].get(c,{}),**industry['starter_tools'],'soldier':data('DATADAV/military')['starting_veterans']}
def check():
 for c,cat in catalog.items():
  have={k for k,v in available(c).items() if v}
  todo={k:d for k,d in cat.items() if d['enabled']}
  missing={}
  while todo:
   prev=len(todo)
   for k,d in list(todo.items()):
    need=set(d['cost'])|set(d['input'])|({d['tool']} if d['tool'] else set())
    missing[k]=need-have
    if missing[k]:continue
    have.update(d['output']);have.update(d.get('tool_choices',[]))
    if have.intersection(industry['food_preference']):have.add('food')
    del todo[k]
   if prev==len(todo):break
  print(c,'unreachable', {k:missing[k] for k in todo})
  assert not todo
if __name__=='__main__':check()
def sinks():
 for c,cat in catalog.items():
  active=[d for d in cat.values() if d['enabled']]
  made={r for d in active for r in d['output']}
  used={r for d in active for r in {**d['cost'],**d['input']}}
  used.update(o['resource'] for o in industry['offerings'].values() if o.get('culture',c)==c)
  used.update(industry['food_preference'])
  used.update(['tools','coins','soldier','ox'])
  assert not made-used,(c,made-used)
  assert industry['timber'][c] in made
  assert not {r for d in active for r in {**d['cost'],**d['input']} if r!='food' and r not in made}
  assert made.intersection(industry['food_preference'])
  assert all(d['tool'] in cat['smith']['tool_choices'] for d in active if d['tool'])
  print(c,len(active),'sites',len(made),'outputs with use')
if __name__=='__main__':sinks()
