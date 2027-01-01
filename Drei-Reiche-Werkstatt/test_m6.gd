extends SceneTree
const Hex=preload("res://hex_grid.gd")
const Sim=preload("res://simulation.gd")
const AI=preload("res://ai_controller.gd")
func _initialize():call_deferred("run")
func step(player,controller,n:int):
	for i in range(n):player.tick(.1);controller.tick(.1)
func verify(player,controller):
	var a=controller.ai
	for p in a.occupied:
		assert(not player.occupied.has(p) and not player.flags.has(p) and not player.road_cells.has(p))
	for p in a.flags:
		assert(not player.occupied.has(p) and not player.flags.has(p) and not player.road_cells.has(p))
		assert(a.flag_used(p)<=a.flag_capacity())
	for r in a.roads:
		assert(a.flags.has(r.a) and a.flags.has(r.b) and r.cargo.size()<=a.transport_capacity(r))
		for i in range(1,r.path.size()):
			assert(Hex.distance(r.path[i-1],r.path[i])==1)
			assert(not player.flags.has(r.path[i]) and not player.road_cells.has(r.path[i]) and not player.occupied.has(r.path[i]))
	for k in a.stock:
		assert(int(a.stock[k])>=0 and int(a.stock[k])<=a.storage_limit(1))
	for p in a.tiles:
		for key in ["height","water","trees","rock","ore","reserve"]:assert(a.tiles[p][key]==player.tiles[p][key])
func run():
	var counts:Array=[]
	for difficulty in ["easy","normal","hard"]:
		var p=Sim.new();p.setup("river",2026,64)
		var c=AI.new();c.setup(p,difficulty)
		var original:Dictionary=p.stock.duplicate()
		step(p,c,450)
		assert(p.stock==original)
		assert(c.ai.buildings.size()>1)
		verify(p,c)
		counts.append(c.decisions)
	assert(counts[0]<counts[1] and counts[1]<counts[2])
	print("PASS three difficulty reaction frequencies at 45s ",counts," with ordinary starting stocks")
	var p=Sim.new();p.setup("river",2026,64)
	var c=AI.new();c.setup(p,"normal")
	var before:Dictionary=p.stock.duplicate()
	var init_world:Dictionary=p.tiles.duplicate(true)
	var start_time:=Time.get_ticks_msec()
	for i in range(24000):
		p.tick(.1);c.tick(.1)
		if i%4000==0:print("AI_PROGRESS ",i," buildings=",c.ai.buildings.size())
		if c.count_type("barracks")>0:
			var produced_types:Dictionary={}
			for id in c.ai.production_ledger:
				produced_types[c.ai.buildings[id].type]=true
			var complete:=true
			for type in ["wood","sawmill","farm","bakery","brewery","coal","iron","smelter","armory","barracks"]:
				if not produced_types.has(type):complete=false
			if complete:break
	verify(p,c)
	assert(p.stock==before)
	assert(c.ai.buildings.size()>=17 and c.ai.receipts.size()>50)
	var types:Dictionary={}
	for id in c.ai.production_ledger:
		types[c.ai.buildings[id].type]=c.ai.production_ledger[id]
	for type in ["wood","sawmill","farm","bakery","brewery","coal","iron","smelter","armory","barracks"]:
		if not types.has(type):print("MISSING AI production ",type," stock ",c.ai.stock)
		assert(types.has(type))
	assert(types.barracks.input.weapons>0 and types.barracks.input.shield>0 and types.barracks.input.beer>0)
	assert(types.barracks.output.soldier>0)
	var changed:=0
	for q in p.tiles:
		if p.tiles[q].trees!=init_world[q].trees or p.tiles[q].reserve!=init_world[q].reserve:changed+=1
	assert(changed>0)
	export_ai(c.ai,p)
	print("PASS autonomous AI constructed and produced full economy -> actual recruit, buildings=",c.ai.buildings.size()," receipts=",c.ai.receipts.size()," shared exhausted/changed cells=",changed," time_ms=",Time.get_ticks_msec()-start_time)
	# Save through actual main entrypoint, preserving both separate graphs, visibility and planning clock.
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.set_process(false)
	game.sim=p;game.rival_controller=c
	game.reset_world(p.culture,p.seed_value,p.size,false)
	assert(game.rival_visual!=null)
	assert(game.save_current_world("user://m6-ai-test.save"))
	var p2=Sim.new();assert(p2.load_game("user://m6-ai-test.save"))
	var c2=AI.new();assert(c2.restore(p2,p2.saved_extras.opponent))
	for i in range(500):p.tick(.1);c.tick(.1);p2.tick(.1);c2.tick(.1)
	assert(p.stock==p2.stock and c.ai.stock==c2.ai.stock and c.ai.buildings==c2.ai.buildings and c.ai.receipts==c2.ai.receipts and c.events==c2.events and c.decisions==c2.decisions)
	print("PASS two-owner save/load 500 deterministic subsequent ticks")
	game.load_saved_world("user://m6-ai-test.save")
	assert(game.rival_controller.active and game.rival_visual!=null)
	print("PASS actual main-scene save/load AI visual entrypoint")
	print("M6_AI_PASS")
	quit()

func export_ai(s,player):
	var c:String=s.culture
	var data:Dictionary={"culture":c,"ai_preview":true,"start":[s.start.x,s.start.y],"tiles":[],"buildings":[],"roads":[],"flags":[],"stock":s.stock}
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

	var map_data:Dictionary={"cells":[],"human":[],"ai":[],"roads":[]}
	for q in player.tiles:
		var t:Dictionary=player.tiles[q]
		map_data.cells.append({"p":[q.x,q.y],"side":player.territory(q),"water":t.water,"trees":t.trees,"height":t.height})
	for b in player.buildings.values():map_data.human.append({"p":[b.p.x,b.p.y],"type":b.type,"done":b.done})
	for b in s.buildings.values():map_data.ai.append({"p":[b.p.x,b.p.y],"type":b.type,"done":b.done})
	for r in s.roads:
		map_data.roads.append(r.path.map(func(q):return [q.x,q.y]))
	var mf:=FileAccess.open("res://M6-ai-map.json",FileAccess.WRITE)
	mf.store_string(JSON.stringify(map_data))
