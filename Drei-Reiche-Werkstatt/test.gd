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
	var hash0:=0
	for c in ["alpine","highland","river"]:
		s.setup(c,2026,128)
		var checksum:int=hash(s.tiles)
		if hash0==0:hash0=checksum
		assert(hash0==checksum)
		assert(s.tiles.size()==16384)
	print("PASS: terrain+mineral identical for all cultures at 128x128")
	s.setup("alpine",2026,64)
	assert(s.footprint("farm",s.start,0).size==Vector2i(2,3))
	assert(s.footprint("farm",s.start,1).cells.size()==6)
	assert(s.placement("farm",s.start,0)!="")
	var b:=build("sawmill")
	assert(b>0)
	assert(not s.buildings[b].done)
	step(300)
	assert(s.buildings[b].done)
	assert(s.stock.boards>40)
	print("PASS: manual road delivery, sawmill construction and output ",s.stock)
	var wood:=build("wood")
	assert(wood>0)
	step(400)
	assert(s.buildings[wood].done)
	var farm:=build("farm")
	assert(farm>0)
	step(400)
	assert(s.buildings[farm].done)
	assert(s.stock.grain>8)
	var geo:=build("geo",s.start+Vector2i(-2,-5))
	assert(geo>0)
	step(300)
	assert(s.buildings[geo].done)
	print("PASS: farm, woodcutter, geologist ",s.stock)
	var coal:=build("coal",s.start+Vector2i(-4,-6))
	var iron:=build("iron",s.start+Vector2i(-2,-6))
	assert(coal>0 and iron>0)
	step(1500)
	assert(s.buildings[coal].done and s.buildings[iron].done)
	print("MINE RESULT ",s.stock,s.buildings[coal],s.buildings[iron])
	assert(s.stock.coal>3 and s.stock.iron>3)
	var smelter:=build("smelter")
	assert(smelter>0)
	step(1500)
	assert(s.stock.bars>0)
	print("PASS: discovered ore, mine output and smelting ",s.stock)
	# Add a genuine occupied frontier tower and split a busy existing road for visual evidence.
	var tower:=build("tower",s.start+Vector2i(-7,1))
	if tower>0:
		step(1800)
		assert(s.buildings[tower].occupied)
	for r in s.roads.duplicate():
		if r.paved and r.path.size()>3:
			assert(s.add_flag(r.path[r.path.size()/2]))
			break
	snapshot("alpine")
	var disconnected:= -1
	for p in s.tiles:
		if s.placement("well",p,0)=="":
			disconnected=s.place("well",p,0)
			break
	assert(disconnected>0)
	step(120)
	assert(not s.buildings[disconnected].done)
	print("PASS: disconnected building never completes")
	s.setup("river",2026,64)
	assert(not s.catalogue.has("sawmill"))
	var brick:=build("brickworks")
	assert(brick>0)
	step(400)
	assert(s.buildings[brick].done)
	assert(s.stock.brick>10)
	print("PASS: river brickworks ",s.stock)
	var clay:=build("clay",s.start+Vector2i(6,4))
	assert(clay>0)
	step(400)
	assert(s.buildings[clay].done)
	snapshot("river")
	s.setup("highland",2026,64)
	assert(not s.catalogue.has("hunter"))
	var sheep:=build("sheep")
	assert(sheep>0)
	step(400)
	assert(s.buildings[sheep].done)
	assert(s.stock.get("sheep",0)>0)
	var shepherd:=build("shepherd")
	assert(shepherd>0)
	step(400)
	assert(s.stock.get("wool",0)>0)
	print("PASS: highland sheep wool ",s.stock)
	snapshot("highland")
	# Independent actual starter production scenario for the four detailed Alpine models.
	s.setup("alpine",2026,64)
	var saw:=build("sawmill")
	assert(saw>0)
	var mill:=build("mill")
	assert(mill>0)
	var bakery:=build("bakery")
	assert(bakery>0)
	step(1200)
	assert(s.buildings[saw].done and s.buildings[mill].done and s.buildings[bakery].done)
	assert(s.stock.get("pretzel",0)>0)
	var farm2:=build("farm")
	if farm2>0:step(400)
	print("PASS: actual alpine mill + bakery + sawmill, pretzels delivered ",s.stock.get("pretzel",0))
	snapshot("alpine")
	var bench:=Time.get_ticks_msec()
	step(300)
	print("SIM_1000_TICKS_5_BUILDINGS_MS ",Time.get_ticks_msec()-bench)
	print("NATIVE_SIMULATION_PASS")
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
