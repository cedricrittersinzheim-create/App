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
	var s=Sim.new()
	var count:=0
	for culture in ["alpine","highland","river"]:
		s.setup(culture,2026,64)
		for type in s.catalogue:
			var sum:Dictionary={}
			for budget in s.phase_budgets(type):
				for res in budget:sum[res]=int(sum.get(res,0))+int(budget[res])
			assert(sum.size()==s.catalogue[type].cost.size())
			for res in sum:assert(sum[res]==int(s.catalogue[type].cost[res]))
			count+=1
	print("PASS exact budget split ",count," catalogue entries")
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.set_process(false)
	game.reset_world("alpine",2026,64)
	s=game.sim
	setup_flat(s)
	game.selection="geo"
	game.click(s.start+Vector2i(8,1))
	var id:int=2
	var b:Dictionary=s.buildings[id]
	step(s,200)
	assert(b.phase==0 and b.progress==0 and not b.done and s.crew.is_empty())
	game.selection="road"
	for i in range(9):game.click(s.hq_flag+Vector2i(i,0))
	assert(s.roads.size()==1)
	s.stock.stone=0
	s.stock.hammer=0
	step(s,200)
	assert(b.phase==0 and b.progress==0 and not b.done)
	s.stock.hammer=1
	s.stock.stone=0
	var exported:Array=[]
	for i in range(300):
		s.tick(.1)
		if b.phase==0 and b.phase_paid:
			game.rebuild()
			var site=game.objects.get_node("Construction_%s_Phase_0"%id)
			var meshes:Array=[]
			collect(site,meshes)
			exported.append({"phase":0,"name":s.phase_name(b),"meshes":meshes})
			break
	assert(exported.size()==1)
	step(s,300)
	assert(b.phase==1 and not b.phase_paid and b.progress==0 and s.crew.has(id))
	print("PASS disconnected / no tools / missing foundation inventory prevent advancement")
	s.stock.stone=52
	var seen:Dictionary={}
	var last_phase:=-1
	var saved:=false
	for i in range(3000):
		s.tick(.1)
		if b.done:break
		if b.phase!=last_phase and b.phase_paid:
			last_phase=b.phase
			seen[b.phase]=true
			game.rebuild()
			var site=game.objects.get_node("Construction_%s_Phase_%d"%[id,b.phase])
			assert(site.get_child_count()>0)
			assert(site.get_node_or_null("Builder_%s"%id)!=null)
			var meshes:Array=[]
			collect(site,meshes)
			exported.append({"phase":b.phase,"name":s.phase_name(b),"meshes":meshes})
		if b.phase==2 and b.phase_paid and not saved:
			assert(s.save_game("user://m3-mid-construction.save"))
			var copy=Sim.new()
			assert(copy.load_game("user://m3-mid-construction.save"))
			assert(copy.crew==s.crew and copy.material_ledger==s.material_ledger and copy.buildings==s.buildings)
			var second=Sim.new()
			assert(second.load_game("user://m3-mid-construction.save"))
			for k in range(100):copy.tick(.1);second.tick(.1)
			assert(copy.buildings==second.buildings and copy.material_ledger==second.material_ledger and copy.receipts==second.receipts)
			saved=true
	assert(b.done and saved and exported.size()==4)
	assert(b.graded_cells==0) # single hex cannot safely alter shared boundary
	assert(b.build_spent.size()==s.catalogue[b.type].cost.size() and s.material_ledger==b.build_spent)
	for res in b.build_spent:assert(b.build_spent[res]==int(s.catalogue[b.type].cost[res]))
	assert(s.crew.is_empty())
	step(s,300)
	assert(s.stock.hammer==1)
	print("PASS real inventory, exact phase consumption and reusable tool return; mid-build reload identical 100 ticks")
	var f=FileAccess.open("res://construction-meshes.json",FileAccess.WRITE)
	f.store_string(JSON.stringify(exported))
	# Test actual source depletion and growth with controlled eligible resources.
	s=Sim.new();s.setup("alpine",2026,64);setup_flat(s)
	var q:Vector2i=s.start+Vector2i(8,1)
	var tree:Vector2i=q+Vector2i(0,-1)
	s.tiles[tree].trees=1
	var wid:int=s.place("wood",q,0)
	assert(wid>0)
	var wb:Dictionary=s.buildings[wid]
	wb.done=true;wb.profession_tool=true
	var path:Array=[]
	for i in range(9):path.append(s.hq_flag+Vector2i(i,0))
	assert(s.connect_road(path))
	for p in Hex.range_cells(q,4):
		if p!=tree and s.tiles.has(p):s.tiles[p].trees=0
	var wood:int=s.stock.wood
	step(s,600)
	assert(s.tiles[tree].trees==0 and s.stock.wood==wood+2)
	step(s,500)
	assert(s.stock.wood==wood+2)
	print("PASS finite wood: one tree yields precisely two delivered wood; stops depleted")
	s=Sim.new();s.setup("alpine",2026,64);setup_flat(s)
	q=s.start+Vector2i(8,1);var rock:Vector2i=q+Vector2i(0,-1)
	for p in Hex.range_cells(q,4):
		if s.tiles.has(p):s.tiles[p].rock=false;s.stone_reserves.erase(p)
	s.tiles[rock].rock=true;s.stone_reserves[rock]=4
	var qid:int=s.place("quarry",q,0);assert(qid>0)
	s.buildings[qid].done=true;s.buildings[qid].profession_tool=true
	path.clear()
	for i in range(9):path.append(s.hq_flag+Vector2i(i,0))
	assert(s.connect_road(path))
	var stone:int=s.stock.stone
	step(s,1200)
	assert(s.stone_reserves[rock]==0 and not s.tiles[rock].rock and s.stock.stone==stone+4)
	print("PASS finite stone output 4, exhausted rock cleared")
	s=Sim.new();s.setup("alpine",2026,64);setup_flat(s)
	q=s.start+Vector2i(8,1)
	var fid:int=s.place("forester",q,0);assert(fid>0)
	s.buildings[fid].done=true;s.buildings[fid].profession_tool=true
	path.clear()
	for i in range(9):path.append(s.hq_flag+Vector2i(i,0))
	assert(s.connect_road(path))
	step(s,125)
	assert(s.saplings.size()>0)
	var plant:Vector2i=s.saplings.keys()[0]
	assert(s.tiles[plant].trees==0)
	step(s,310)
	assert(s.tiles[plant].trees==1)
	print("PASS delayed forester sapling maturity and real tree growth")
	print("M3_CONSTRUCTION_PASS")
	quit()
func collect(node:Node,records:Array):
	if node is Node3D and not node.visible:return
	if node is MeshInstance3D:
		var vertices:Array=[]
		for v in node.mesh.get_faces():
			var p:Vector3=node.global_transform*v
			vertices.append([p.x,p.y,p.z])
		var material=node.get_active_material(0)
		var col=Color.WHITE
		if material is BaseMaterial3D:col=material.albedo_color
		elif material is ShaderMaterial and material.get_shader_parameter("pigment") is Color:col=material.get_shader_parameter("pigment")
		records.append({"vertices":vertices,"color":col.to_html(false)})
	for child in node.get_children():collect(child,records)
