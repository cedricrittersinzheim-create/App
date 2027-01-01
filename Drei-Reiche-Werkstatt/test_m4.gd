extends SceneTree
const Hex=preload("res://hex_grid.gd")
const Sim=preload("res://simulation.gd")
var s=Sim.new()
func _initialize():
	call_deferred("run")
func step(n:int):
	for i in range(n*10):s.tick(0.1)
func path_between(a:Vector2i,b:Vector2i)->Array:
	var queue: Array=[a]
	var visited:Dictionary={a:[a]}
	while not queue.is_empty():
		var p:Vector2i=queue.pop_front()
		for d in s.directions:
			var q:Vector2i=p+d
			if visited.has(q) or not s.tiles.has(q) or not s.owned(q) or absf(float(s.tiles[q].height)-float(s.tiles[p].height))>float(s.build_rules.road.max_slope) or s.tiles[q].water or s.tiles[q].trees>0 or s.tiles[q].ore!="" or s.occupied.has(q) or s.road_cells.has(q) or s.job_claims.has(q):continue
			if s.flags.has(q) and q!=b:continue
			var path:Array=visited[p].duplicate()
			path.append(q)
			if q==b:return path
			visited[q]=path
			queue.append(q)
	return []
func build(type:String, target:Vector2i=Vector2i(-1,-1))->int:
	var candidates:Array=[]
	if target.x<0:target=s.start
	for y in range(-10,11):
		for x in range(-10,11):
			candidates.append(s.start+Vector2i(x,y))
	candidates.sort_custom(func(a,b):return Hex.distance(a,target)<Hex.distance(b,target))
	for p in candidates:
		for rot in range(6):
			if s.placement(type,p,rot)!="":continue
			var fp:Dictionary=s.footprint(type,p,rot)
			# Simulate footprint temporarily to test where a manual road could be clicked.
			for q in fp.cells:s.occupied[q]=-1
			var path:Array=[]
			for flag in s.flags:
				path=path_between(flag,fp.flag)
				if not path.is_empty():break
			for q in fp.cells:s.occupied.erase(q)
			if path.is_empty():continue
			var id:int=s.place(type,p,rot)
			assert(id>0)
			assert(s.connect_road(path))
			return id
	return -1

func run():
	s.setup("alpine",2026,64)
	# Physical build and matching tool gating.
	var farm:=build("farm")
	assert(farm>0)
	s.stock.hoe=0
	step(250)
	assert(s.buildings[farm].done and not s.buildings[farm].get("profession_tool",false))
	assert(s.stock.grain==8)
	s.stock.hoe=1
	step(250)
	assert(s.professions.has(farm) and s.professions[farm].tool=="hoe" and s.stock.hoe==0 and s.stock.grain>8)
	print("PASS farm cannot produce without delivered hoe, actual matching tool bound")
	s.stock.hoe=4 # separate fixture supplies future matching tools
	var mill:=build("mill")
	var bakery:=build("bakery")
	var pig:=build("pig")
	var butcher:=build("butcher")
	var well:=build("well")
	var brewery:=build("brewery")
	assert(mill>0 and bakery>0 and pig>0 and butcher>0 and well>0 and brewery>0)
	step(3000)
	assert(int(s.stock.get("pretzel",0))>0)
	assert(int(s.stock.get("meat",0))>0)
	assert(int(s.stock.get("beer",0))>0)
	assert(s.production_ledger[butcher].input.pig_live>0)
	assert(s.production_ledger[bakery].input.flour>0)
	print("PASS food chain farm-mill-bakery, pig-butcher, well-brewery; actual recipe ledger")
	s.setup("alpine",2026,64)
	var geo:=build("geo",s.start+Vector2i(-2,-5))
	assert(geo>0)
	step(500)
	assert(s.buildings[geo].occupied and s.buildings[geo].survey_index==Hex.range_cells(s.buildings[geo].p,5).size())
	assert(s.tiles[s.start+Vector2i(-4,-6)].known)
	var coal:=build("coal",s.start+Vector2i(-4,-6))
	var iron:=build("iron",s.start+Vector2i(-2,-6))
	var gold:=build("gold",s.start+Vector2i(0,-6))
	var granite:=build("graniteMine",s.start+Vector2i(2,-6))
	assert(coal>0 and iron>0 and gold>0 and granite>0)
	s.stock.fish=0
	step(500)
	for id in [coal,iron,gold,granite]:
		assert(s.buildings[id].done and not s.production_ledger.has(id))
		s.tiles[s.buildings[id].p].reserve=4
	s.stock.fish=40
	step(2500)
	for id in [coal,iron,gold,granite]:
		assert(s.tiles[s.buildings[id].p].reserve==0)
		var r=s.mine_ore(s.buildings[id].type)
		assert(s.production_ledger[id].output[r]==4)
		assert(s.production_ledger[id].input.fish>0)
	print("PASS sequential geology, four finite ores exactly 4 each, no mining without real food")
	var smelter:=build("smelter")
	var smith:=build("smith")
	var armor:=build("armory")
	var mint:=build("mint")
	assert(smelter>0 and smith>0 and armor>0 and mint>0)
	s.stock.iron+=24;s.stock.coal+=24;s.stock.gold+=8
	s.stock.axe=0
	step(3000)
	assert(int(s.stock.get("bars",0))>=0 and s.production_ledger[smelter].output.bars>0)
	assert(s.production_ledger[smith].input.bars>0 and int(s.stock.axe)>0)
	assert(int(s.stock.get("weapons",0))>0 and int(s.stock.get("shield",0))>0 and int(s.stock.get("coins",0))>0)
	print("PASS metal chain smelter, matching toolmaker, weapons/shields, gold coins")
	snapshot("alpine")
	# Saturated final inventory cannot overfill. Actual carrier waits and resumes.
	s.setup("alpine",2026,64)
	geo=build("geo")
	assert(geo>0)
	step(500)
	var b:Dictionary=s.buildings[geo]
	b.stock.fixture=s.storage_limit(geo)
	assert(s.shipment(s.hq_flag,b.flag,"fixture",1,geo)==1)
	step(300)
	var waiting:=false
	for r in s.roads:
		if r.state=="waiting_arrival":waiting=true
	assert(waiting and int(b.stock.fixture)==s.storage_limit(geo))
	b.stock.fixture-=1
	step(100)
	assert(int(b.stock.fixture)==s.storage_limit(geo))
	assert(s.save_game("user://m4-industry-test.save"))
	var copy=Sim.new()
	assert(copy.load_game("user://m4-industry-test.save") and copy.professions==s.professions and copy.production_ledger==s.production_ledger)
	for i in range(500):s.tick(.1);copy.tick(.1)
	assert(s.buildings==copy.buildings and s.stock==copy.stock and s.receipts==copy.receipts and s.professions==copy.professions and s.production_ledger==copy.production_ledger)
	print("PASS full final store blocks real carrier; resumes; 500 ticks after reload equal")
	print("M4_INDUSTRY_PASS")
	quit()

func snapshot(c:String):
	var data:Dictionary={"culture":c,"start":[s.start.x,s.start.y],"tiles":[],"buildings":[],"roads":[],"flags":[],"stock":s.stock}
	for p in s.tiles:
		if Hex.distance(p,s.start)>17:continue
		var t:Dictionary=s.tiles[p].duplicate()
		t["p"]=[p.x,p.y]
		data.tiles.append(t)
	for b in s.buildings.values():
		var q:Dictionary=b.duplicate()
		q.p=[b.p.x,b.p.y]
		q.size=[b.size.x,b.size.y]
		q.flag=[b.flag.x,b.flag.y]
		data.buildings.append(q)
	for r in s.roads:
		var path:Array=[]
		for p in r.path:path.append([p.x,p.y])
		data.roads.append({"path":path,"t":r.t,"cargo":r.cargo.map(func(q):return {"id":q.id,"res":q.res}),"uses":r.uses,"paved":r.paved,"animal_id":r.animal_id,"dir":r.dir,"state":r.state})
	for p in s.flags:data.flags.append({"p":[p.x,p.y],"goods":s.flags[p].map(func(q):return {"id":q.id,"res":q.res}),"reserved":s.reserved.get(p,0)})
	var f:=FileAccess.open("res://snapshot-"+c+".json",FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
