extends SceneTree
const Hex=preload("res://hex_grid.gd")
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
		var end:Vector2i=s.buildings[2].flag
		var blocked:Vector2i=s.hq_flag+Vector2i(4,0)
		s.tiles[blocked].water=true
		game.selection="road";game.click(s.hq_flag)
		var preview:Array=game.road_preview_to(end)
		assert(preview.size()>9 and not preview.has(blocked))
		for i in range(1,preview.size()):assert(Hex.distance(preview[i-1],preview[i])==1)
		game.last_hover=end;game.build_overlay.update_preview()
		assert(game.build_overlay.preview_mesh.visible)
		assert(game.build_overlay.road_tooltip().contains(str(preview.size()-1)+" Kanten"))
		game.click(end,split)
		assert(s.roads.size()==(1+floori(float(preview.size()-2)/4.) if split else 1))
		assert(s.roads[0].path.front()==s.hq_flag)
		for r in s.roads:assert(not r.path.has(blocked))
	print("PASS arbitrary two-click start/end real obstacle detour preview, one carrier default, Shift subdivides")
	quit()
