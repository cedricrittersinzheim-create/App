extends SceneTree
func _initialize():call_deferred("run")
func run():
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.set_process(false)
	for split in [false,true]:
		game.reset_world("alpine",2026,64)
		var s=game.sim
		for p in s.cells(s.start+Vector2i(-2,-1),Vector2i(14,7)):
			s.tiles[p].trees=0;s.tiles[p].water=false;s.tiles[p].ore="";s.tiles[p].height=0.
		game.selection="geo";game.click(s.start+Vector2i(8,1))
		game.selection="road"
		for i in range(9):game.click(s.hq_flag+Vector2i(i,0),split and i==8)
		assert(s.roads.size()==(2 if split else 1))
		assert(s.flags.size()==(3 if split else 2))
		if split:assert(s.roads[0].path.size()==5 and s.roads[1].path.size()==5)
		else:assert(s.roads[0].path.size()==9)
	print("PASS arbitrary 8-edge clicked road stays one carrier by default; Shift adds midpoint and 2 carriers")
	quit()
