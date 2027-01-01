extends SceneTree
const Hex=preload("res://hex_grid.gd")
func _initialize():
	call_deferred("run")
func run():
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.set_process(false)
	game.reset_world("river",2026,64)
	var s=game.sim
	for p in s.cells(s.start+Vector2i(-2,-1),Vector2i(14,7)):
		s.tiles[p].trees=0;s.tiles[p].water=false;s.tiles[p].ore="";s.tiles[p].height=0.
	# invoke player-facing input paths, not direct build APIs.
	game.selection="geo"
	game.click(s.start+Vector2i(8,1))
	assert(s.buildings.size()==2)
	var id:int=2
	s.buildings[id].done=true
	s.buildings[id].occupied=true
	game.selection="road"
	for i in range(9): game.click(s.hq_flag+Vector2i(i,0))
	assert(s.roads.size()==1)
	var left:=36
	for i in range(6000):
		if left>0:left-=s.shipment(s.hq_flag,s.buildings[id].flag,"fixture",left,id)
		s.tick(.1)
		if left==0 and s.receipts.size()==36:break
	assert(left==0 and s.receipts.size()==36)
	assert(s.roads[0].animal_id>0)
	assert(s.shipment(s.hq_flag,s.buildings[id].flag,"wood",6,id)==6)
	assert(s.roads[0].paved)
	game.rebuild()
	assert(game.objects.get_node_or_null("PavedRoads")!=null)
	assert(game.objects.get_node_or_null("TerritoryBorder")!=null)
	assert(game.carriers.get_child_count()==1 and game.carriers.get_child(0).legs.size()==2)
	assert(game.carriers.get_child(0).get_node_or_null("LoadAnimal")!=null)
	assert(game.flag_goods.multimesh.instance_count==6)
	game.weather.set_mode(2)
	for i in range(20):game.update_weather(.2)
	assert(game.weather.rain>.7)
	var paved=game.objects.get_node("PavedRoads").material_override
	assert(paved.get_shader_parameter("rain")>.7)
	assert(game.flags_visual.size()==s.flags.size())
	game.selection="flag"
	game.click(s.roads[0].path[4])
	game.rebuild()
	assert(s.roads.size()==2 and game.carriers.get_child_count()==2)
	assert(game.flags_visual.size()==s.flags.size())
	assert(game.save_current_world("user://m2-integration-regression.save"))
	var old_hour:float=game.weather.hour
	game.reset_world("alpine",100,64)
	game.load_saved_world("user://m2-integration-regression.save")
	assert(game.sim.culture=="river" and game.sim.roads.size()==2)
	assert(game.weather.mode==2 and is_equal_approx(game.weather.hour,old_hour))
	assert(game.flags_visual.size()==game.sim.flags.size())
	game._process(.05)
	assert(game.objects.get_node_or_null("TerritoryBorder")!=null)
	print("M2_INTEGRATION_PASS: player input building + road + split; paved mesh; two animated carriers; rain/wind on paved material; weather + economy restored")
	quit()
