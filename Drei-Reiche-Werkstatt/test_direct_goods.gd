extends SceneTree
var g
func _initialize():call_deferred("run")
func shot(label):
	if DisplayServer.get_name()=="headless" or OS.get_environment("DR_SHOTS")=="":return
	for i in 6:await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(OS.get_environment("DR_SHOTS")+"/"+label+".png")==OK)
const Goods=preload("res://wares.gd")
func run():
	var unique:Dictionary={}
	for k in Goods.NAMES:
		var mesh=Goods.mesh(k)
		assert(mesh and mesh.get_aabb().has_volume())
		assert(Goods.icon(k) and Goods.icon(k,512))
		unique[Goods.NAMES[k]]=true
	print("GOODS_PASS ",unique.size()," GLBs and both image sizes")
	assert(unique.size()==46)
	g=load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.menu_m7.close_menu()
	g.reset_world("alpine",2026,64)
	g.set_process(false)
	var s=g.sim
	for p in s.cells(s.start+Vector2i(-10,-5),Vector2i(16,10)):
		s.tiles[p].trees=0
		s.tiles[p].water=false
		s.tiles[p].ore=""
		s.tiles[p].rock=false
		s.tiles[p].height=0.
	var path=[]
	for i in 10:path.append(s.hq_flag-Vector2i(i,0))
	assert(s.add_flag(path.back()) and s.connect_road(path))
	for row in [["brewery",2],["well",5],["brewery",7],["farm",9]]:
		var kind:String=row[0]
		var point:Vector2i=path[row[1]]-Vector2i(0,int(s.catalogue[kind].size[1]))
		var id=s.place(kind,point,0)
		assert(id>0)
		var b=s.buildings[id]
		b.done=true
		b.profession_tool=true
	s.stock.grain=20
	s.stock.water=20
	var far=s.buildings[2]
	var well=s.buildings[3]
	var near=s.buildings[4]
	var farm=s.buildings[5]
	well.pending.water=1
	farm.pending.grain=1
	s.tick(.1)
	for src in [well,farm]:
		var parcel=s.flags[src.flag][0]
		assert(parcel.dest==near.flag and parcel.target==near.id and parcel.path.size()==1)
	assert(s.flags[s.hq_flag].all(func(parcel):return parcel.target==far.id))
	for i in 7:s.tick(.1)
	g.focus=g.position_of(near.flag)+Vector3(-.2,0,-.2)
	g.zoom=3.
	g.yaw=0.
	g.rebuild()
	g.update_camera()
	g.update_weather(0.)
	g.hud_m8.update(2.)
	var loads:Array=[]
	for frame in 36:
		for i in s.roads.size():
			g.animate_carrier(i,.1,0.)
			for parcel in s.roads[i].cargo:
				if parcel.target==near.id and not parcel.res in loads:
					loads.append(parcel.res)
					assert(g.carriers.get_child(i).has_node("Traglast"))
					print("HAND_PASS ",parcel.res)
					await shot("Direktlieferung" if parcel.res=="water" else "Getreide")
		s.tick(.1)
	assert("water" in loads and "grain" in loads)
	var copy=preload("res://simulation.gd").new()
	assert(copy.load_state(s.state_dict().duplicate(true)))
	for i in 137:
		s.tick(.1)
		copy.tick(.1)
	assert(s.receipts==copy.receipts and s.buildings==copy.buildings)
	assert(s.production_ledger[near.id].output.beer>=2)
	assert(near.stock.water+near.requested.water<=3 and near.stock.grain+near.requested.grain<=3)
	print("DIRECT_PASS grain + water to nearest brewery with HQ stocked, beer produced")
	for i in 6:
		var deposit=s.tiles[s.start+Vector2i(i-8,-2)]
		deposit.ore=s.ore_types[i]
		deposit.known=true
		deposit.reserve=10
	s.survey_epoch+=1
	g.zoom=4.7
	g.yaw=0.
	g.focus=g.position_of(s.start+Vector2i(-5,-2))
	g.rebuild()
	g.update_camera()
	g.update_weather(0.)
	g.hud_m8.update(2.)
	assert(g.objects.get_node_or_null("Fund_iron")!=null)
	await shot("Bodenschaetze")
	g.focus=g.position_of(near.flag)+Vector3(-.2,0,-.2)
	g.zoom=3.
	g.update_camera()
	g.job_visual.animate(.1)
	for i in s.roads.size():g.animate_carrier(i,.1,0.)
	g.click(near.p)
	g.hud_m8.update(2.)
	await shot("Brauerei")
	print("SIGNS_PASS 6 ores")
	g.menu_m7.front.shutdown_game()
