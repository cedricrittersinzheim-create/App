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
	for c in ["alpine","highland","river"]:
		s.setup(c,2026,64)
		assert(s.culture_profile.name!="")
		var farm:=build("farm")
		var well:=build("well")
		assert(farm>0 and well>0)
		step(500)
		assert(s.buildings[farm].done and s.buildings[well].done)
		s.buildings[farm].paused=true;s.buildings[well].paused=true
		var unique:Array=[]
		var results:Array=[]
		if c=="alpine":
			unique=["mill","bakery","brewery"];results=["pretzel","beer"]
			assert(int(s.catalogue.sawmill.productivity)==120 and int(s.catalogue.quarry.productivity)==90)
		elif c=="highland":
			unique=["sheep","shepherd","weaver","distillery"];results=["kilt","whisky"]
			assert(not s.rules.can_pave and int(s.catalogue.quarry.productivity)==120 and int(s.catalogue.sawmill.productivity)==105)
		else:
			unique=["clay","brickworks","dairy","cheese"];results=["brick","cheese"]
			assert(not s.catalogue.has("sawmill") and s.catalogue.farm.input.water==1 and int(s.catalogue.clay.productivity)==120)
		var ids:Array=[]
		for type in unique:
			var id:=build(type);assert(id>0);ids.append(id)
			for k in range(16000):
				s.tick(.1)
				if s.production_ledger.has(id):
					var output:Dictionary=s.production_ledger[id].output
					var units:=0
					for n in output.values():units+=int(n)
					if units>=8:break
			assert(s.buildings[id].done and s.production_ledger.has(id))
			s.buildings[id].paused=true
			step(200)
		step(300)
		for id in ids:
			if not (s.buildings[id].done and s.production_ledger.has(id)):print("UNREADY ",s.buildings[id]," stock ",s.stock)
			assert(s.buildings[id].done and s.production_ledger.has(id))
		for res in results:assert(int(s.stock.get(res,0))>0)
		print("PASS culture ",c," unique produced ",results," ledgers ",ids)
		assert(s.save_game("user://m7-culture-test.save"))
		var copy=Sim.new();assert(copy.load_game("user://m7-culture-test.save"))
		for i in range(100):s.tick(.1);copy.tick(.1)
		assert(s.stock==copy.stock and s.buildings==copy.buildings and s.production_ledger==copy.production_ledger)
	print("M7_CULTURE_PASS")
	quit()
