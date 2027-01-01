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
	assert(s.enemy_posts.size()>0)
	var enemy:Vector2i=s.enemy_posts.keys()[0]
	assert(s.territory(s.start)==1 and s.territory(enemy)==2)
	assert(not s.tiles[enemy].seen)
	var neutral:=false
	for p in s.tiles:
		if s.territory(p)==0:neutral=true;break
	assert(neutral)
	var barracks:=build("barracks")
	var tower:=build("tower",s.start+Vector2i(-8,0))
	assert(barracks>0 and tower>0)
	s.stock.soldier=0
	step(500)
	assert(s.buildings[tower].done and not s.buildings[tower].occupied and not s.production_ledger.has(barracks))
	s.stock.weapons=1;s.stock.shield=1;s.stock.beer=1
	step(500)
	assert(s.production_ledger[barracks].input.weapons==1 and s.production_ledger[barracks].input.shield==1 and s.production_ledger[barracks].input.beer==1)
	assert(s.production_ledger[barracks].output.soldier==1)
	assert(s.buildings[tower].garrison.size()==1)
	assert(s.buildings[tower].occupied)
	assert(s.tiles[enemy].seen)
	export_map("before")
	print("PASS no garrison without actual recruit; weapon shield beer consumed and soldier delivered")
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.set_process(false)
	game.sim=s
	game.rebuild()
	assert(game.objects.get_node_or_null("EnemyBorder")!=null)
	game.cancel_tool()
	game.click(enemy)
	game.hud_m8.update(1.)
	assert(s.battles.is_empty() and game.hud_m8.attack_row.visible)
	game.hud_m8.strike.pressed.emit()
	assert(s.battles.size()==1 and s.battles[0].distance==0.0)
	assert(not s.buildings[tower].occupied)
	game.rebuild()
	assert(game.military_visuals.size()==1)
	step(2)
	assert(s.battles[0].distance>0 and s.battles[0].state=="march")
	while not s.battles.is_empty() and s.battles[0].state!="duel":s.tick(.1)
	assert(not s.battles.is_empty())
	game.rebuild();game.animate_military(.1)
	var export:Array=[]
	for actor in game.military_visuals.values()[0]:collect(actor,export)
	for actor in game.enemy_visuals[enemy]:collect(actor,export)
	var f:=FileAccess.open("res://M5-duel-meshes.json",FileAccess.WRITE);f.store_string(JSON.stringify(export))
	assert(s.save_game("user://m5-midfight-test.save"))
	var copy=Sim.new()
	assert(copy.load_game("user://m5-midfight-test.save"))
	for i in range(200):s.tick(.1);copy.tick(.1)
	assert(s.battle_history==copy.battle_history and s.enemy_posts==copy.enemy_posts and s.buildings==copy.buildings and s.battles==copy.battles)
	assert(s.battle_history.back().result=="repelled" and s.enemy_posts[enemy].owner==2)
	print("PASS player-selectable march, actual path, duel, failed attack, midfight reload 200 identical ticks")
	# Second recruit requires new material; actual coin delivery raises rank before attack.
	s.stock.weapons=1;s.stock.shield=1;s.stock.beer=1;s.stock.coins=1
	step(700)
	assert(s.buildings[tower].garrison.size()==1 and s.buildings[tower].garrison[0].rank==2)
	assert(s.stock.coins==0)
	assert(s.attack(tower,enemy,1)=="")
	step(100)
	assert(s.battle_history.back().result=="capture" and s.enemy_posts[enemy].owner==1 and s.territory(enemy)==1)
	assert(s.enemy_posts[enemy].garrison.size()==1 and s.enemy_posts[enemy].garrison[0].rank==2)
	export_map("after")
	s.set_guard_goal(s.buildings[tower],0)
	s.stock.soldier=1
	game.cancel_tool()
	game.click(enemy)
	game.hud_m8.update(1.)
	assert(game.hud_m8.guard_row.visible and game.hud_m8.withdraw.disabled)
	game.hud_m8.reinforce.pressed.emit()
	step(100)
	assert(s.enemy_posts[enemy].garrison.size()==2)
	game.hud_m8.update(1.)
	game.hud_m8.withdraw.pressed.emit()
	step(100)
	assert(s.enemy_posts[enemy].garrison.size()==1 and s.stock.soldier==1)
	print("OUTPOST_PASS captured post reinforced and withdrawn")
	print("PASS physically supplied coin promotion, successful capture, hostile territory changes to own")
	# Separate complete production loop: no finished gear or troops in starter stock.
	s.setup("alpine",2026,64)
	s.stock.soldier=0
	s.stock.bars=8
	var armory:=build("armory")
	var brewery:=build("brewery")
	var recruit:=build("barracks")
	var guard:=build("guardhut")
	assert(armory>0 and brewery>0 and recruit>0 and guard>0)
	assert(int(s.stock.get("weapons",0))==0 and int(s.stock.get("shield",0))==0 and int(s.stock.get("beer",0))==0)
	step(2000)
	assert(s.production_ledger[armory].output.weapons>0 and s.production_ledger[armory].output.shield>0 and s.production_ledger[brewery].output.beer>0)
	assert(s.production_ledger[recruit].input.weapons>0 and s.production_ledger[recruit].input.shield>0 and s.production_ledger[recruit].input.beer>0)
	assert(s.buildings[guard].occupied and s.buildings[guard].garrison.size()==2)
	print("PASS physical armory/brewery -> barracks -> occupied guardhut, zero starting finished goods or troops")
	print("M5_MILITARY_PASS")
	quit()
func collect(node:Node,records:Array):
	if node is Node3D and not node.visible:return
	if node is MeshInstance3D:
		var vertices:Array=[]
		for v in node.mesh.get_faces():
			var p:Vector3=node.global_transform*v
			vertices.append([p.x,p.y,p.z])
		var col:Color=node.get_active_material(0).albedo_color
		records.append({"vertices":vertices,"color":col.to_html(false)})
	for child in node.get_children():collect(child,records)

func export_map(name:String):
	var cells:Array=[]
	for p in s.tiles:
		if Hex.distance(p,s.start)>25:continue
		var t:Dictionary=s.tiles[p]
		cells.append({"p":[p.x,p.y],"side":s.territory(p),"seen":t.seen,"water":t.water,"height":t.height,"trees":t.trees})
	var posts:Array=[]
	for e in s.enemy_posts.values():posts.append({"p":[e.p.x,e.p.y],"side":e.owner,"garrison":e.garrison.size()})
	for b in s.buildings.values():
		if s.military.garrisons.has(b.type):posts.append({"p":[b.p.x,b.p.y],"side":1 if b.occupied else 0,"garrison":b.get("garrison",[]).size()})
	var f=FileAccess.open("res://M5-territory-"+name+".json",FileAccess.WRITE)
	f.store_string(JSON.stringify({"cells":cells,"posts":posts,"start":[s.start.x,s.start.y]}))
