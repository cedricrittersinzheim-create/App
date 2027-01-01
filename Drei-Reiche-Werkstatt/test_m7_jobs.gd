extends SceneTree
const Hex=preload("res://hex_grid.gd")
const Sim=preload("res://simulation.gd")
func _initialize():call_deferred("run")
func step(s,n:int):
	for i in range(n):s.tick(.1)
func setup_flat(s):
	for p in s.cells(s.start+Vector2i(-2,-1),Vector2i(14,7)):
		s.tiles[p].trees=0;s.tiles[p].water=false;s.tiles[p].ore="";s.tiles[p].height=0.
func run():
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.set_process(false)
	var s=game.sim
	setup_flat(s)
	var q:Vector2i=s.start+Vector2i(8,1)
	var tree:Vector2i=q+Vector2i(0,-1)
	for p in Hex.range_cells(q,4):
		if s.tiles.has(p):s.tiles[p].trees=0
	s.tiles[tree].trees=1
	game.selection="wood";game.click(q)
	assert(s.buildings.size()==2)
	var b:Dictionary=s.buildings[2]
	game.selection="road";game.click(s.hq_flag)
	var preview:Array=game.road_preview_to(b.flag)
	assert(preview.size()==9)
	game.click(b.flag)
	assert(s.roads.size()==1)
	var exports:Array=[]
	var captured:Dictionary={}
	for i in range(5000):
		s.tick(.1)
		if not b.has("job"):continue
		var j:Dictionary=b.job
		if j.phase=="outbound" and j.distance>0.5 and not captured.has("outbound"):
			assert(s.tiles[tree].trees==1 and j.cargo.is_empty() and not s.production_ledger.has(2))
			capture(game,j,exports);captured.outbound=true
		if j.phase=="work" and j.progress>.4 and not captured.has("work"):
			assert(s.tiles[tree].trees==1 and j.cargo.is_empty())
			capture(game,j,exports);captured.work=true
		if j.phase=="return" and j.distance>.2:
			assert(s.tiles[tree].trees==0 and j.cargo.wood==2 and b.pending.is_empty() and not s.production_ledger.has(2))
			capture(game,j,exports);captured.return=true
			break
	assert(captured.size()==3 and s.job_claims[tree]==2)
	assert(s.save_game("user://m7-job-mid-return.save"))
	var copy=Sim.new();assert(copy.load_game("user://m7-job-mid-return.save"))
	assert(copy.buildings==s.buildings and copy.job_claims==s.job_claims)
	step(s,400);step(copy,400)
	assert(s.buildings==copy.buildings and s.stock==copy.stock and s.production_ledger==copy.production_ledger and s.receipts==copy.receipts)
	assert(s.production_ledger[2].output.wood==2 and s.stock.wood==12 and not s.job_claims.has(tree))
	assert(s.tiles[tree].trees==0)
	var f:=FileAccess.open("res://M7-wood-actual-meshes.json",FileAccess.WRITE);f.store_string(JSON.stringify(exports))
	print("PASS wood actual outbound/work/return; tree removed at work completion; 2 cargo held by worker, no output before returned; physical road delivery, save and 400 identical ticks")
	# Show actual priority alters queue selection without changing cargo identity or total.
	s.setup("alpine",2026,64);setup_flat(s)
	var g:int=s.place("geo",s.start+Vector2i(8,1),0)
	var road:Array=[]
	for i in range(9):road.append(s.hq_flag+Vector2i(i,0))
	assert(s.connect_road(road))
	assert(s.shipment(s.hq_flag,s.buildings[g].flag,"wood",1,g)==1)
	assert(s.shipment(s.hq_flag,s.buildings[g].flag,"stone",1,g)==1)
	assert(s.eligible(s.hq_flag,0)[0].res=="wood")
	s.adjust_priority("stone",1)
	assert(s.eligible(s.hq_flag,0)[0].res=="stone")
	s.adjust_priority("stone",-1)
	assert(s.eligible(s.hq_flag,0)[0].res=="wood")
	print("PASS real eligible queue earlier/later priority, FIFO default restored")
	for typ in ["quarry","forester"]:
		s=Sim.new();s.setup("alpine",2026,64);setup_flat(s)
		q=s.start+Vector2i(8,1)
		var rock:Vector2i=q+Vector2i(0,-1)
		if typ=="quarry":
			for p in Hex.range_cells(q,4):
				if s.tiles.has(p):s.tiles[p].rock=false;s.stone_reserves.erase(p)
			s.tiles[rock].rock=true;s.stone_reserves[rock]=4
		var id:int=s.place(typ,q,0);assert(id>0)
		road.clear()
		for i in range(9):road.append(s.hq_flag+Vector2i(i,0))
		assert(s.connect_road(road))
		var saw_work:=false
		for i in range(5000):
			s.tick(.1)
			var building:Dictionary=s.buildings[id]
			if not building.has("job"):continue
			var j:Dictionary=building.job
			if j.phase=="work":saw_work=true
			if j.phase=="return":
				assert(saw_work)
				if typ=="quarry":
					assert(j.cargo.stone==2 and s.stone_reserves[rock]==2 and not s.production_ledger.has(id))
				else:assert(j.cargo.is_empty() and s.saplings.has(j.target) and s.tiles[j.target].trees==0)
				break
		assert(saw_work)
		step(s,400)
		if typ=="quarry":assert(s.stock.stone>52-int(s.catalogue.quarry.cost.stone))
		else:assert(s.saplings.size()>0 or s.tiles.values().any(func(t):return t.trees>0))
	print("PASS actual quarry removal/cargo and actual forester walk/plant/return; no output while away")
	print("M7_JOB_LOGIC_PASS")
	quit()
func capture(game,j:Dictionary,exports:Array):
	game.rebuild()
	# Reset interpolation to precise test state, then collect actual native actor faces.
	for i in range(20):game.job_visual.animate(.1,0.)
	var meshes:Array=[]
	collect(game.job_visual,meshes)
	assert(not meshes.is_empty())
	for batch in game.landscape.nature_batches:
		if not (str(batch.key).begins_with("pine-") or str(batch.key).begins_with("leaf-")):continue
		for i in range(batch.poses.size()):
			var pose:Transform3D=batch.poses[i]
			if Hex.cell(Vector2(pose.origin.x,pose.origin.z))!=j.target:continue
			var vertices:Array=[]
			for v in batch.mesh.get_faces():
				var p:Vector3=pose*v;vertices.append([p.x,p.y,p.z])
			var color:Color=Color("#65472f") if str(batch.key).ends_with("-trunk") else batch.colors[i]
			meshes.append({"vertices":vertices,"color":color.to_html(false)})
	var path:Array=[]
	for p in j.path:path.append([p.x,p.y])
	exports.append({"phase":j.phase,"distance":j.distance,"cargo":j.cargo.duplicate(),"path":path,"meshes":meshes})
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
