extends SceneTree
var g
func _initialize():call_deferred("run")
func shot(label):
	if DisplayServer.get_name()=="headless" or OS.get_environment("DR_SHOTS")=="":return
	for i in 6:await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(OS.get_environment("DR_SHOTS")+"/"+label+".png")==OK)
func run():
	g=load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.menu_m7.close_menu()
	g.reset_world("alpine",2026,64)
	g.current_speed=0.
	g.set_process(false)
	var s=g.sim
	for p in s.cells(s.start+Vector2i(-7,-1),Vector2i(12,7)):
		s.tiles[p].trees=0
		s.tiles[p].water=false
		s.tiles[p].ore=""
		s.tiles[p].rock=false
		s.tiles[p].height=0.
	var path=[]
	for i in 7:path.append(s.hq_flag-Vector2i(i,0))
	assert(s.add_flag(path.back()) and s.connect_road(path))
	var flag=path[4]
	var pos=flag-Vector2i(0,1)
	g.selection="well"
	g.click(pos)
	assert(s.buildings.has(2) and s.buildings[2].flag==flag)
	assert(s.flags.size()==3 and s.roads.size()==2 and s.route(flag,s.hq_flag).size()==1)
	assert(s.placement("well",flag+Vector2i(0,1),3)!="")
	assert(s.place("well",path.back()-Vector2i(0,1),0)==3 and s.flags.size()==3)
	assert(s.dismantle(2).begins_with("Gebäude entfernt"))
	assert(s.roads.size()==1 and s.flags.size()==2 and s.road_cells.has(flag))
	assert(s.route(path.front(),path.back()).size()==1)
	assert(s.place("well",pos,0)>0)
	print("ENTRANCE_PASS road split, exclusive entrance and existing terminal")
	g.menu_m7.front.shutdown_game()
