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
	g.selection="sawmill"
	g.click(s.start+Vector2i(-6,0))
	var site=s.buildings[2]
	g.rebuild()
	g.focus=g.position_of(site.flag).lerp(g.position_of(s.hq_flag),.5)
	g.zoom=8.
	g.target_zoom=8.
	g.update_camera()
	g.update_weather(0.)
	assert(g.selection=="inspect")
	var flag=g.flags_visual.filter(func(node):return node.get_meta("cell")==site.flag)[0]
	var mouse=g.camera.unproject_position(flag.to_global(Vector3(.23,0,0)))
	assert(g.road_pick(mouse)==site.flag)
	var e=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=true
	e.position=mouse
	g._unhandled_input(e)
	assert(g.selection=="road" and g.road_path==[site.flag])
	g.hover(s.hq_flag)
	g.build_overlay.update()
	var mesh=g.build_overlay.preview_mesh
	assert(mesh.visible and mesh.material_override.shader==preload("res://road.gdshader"))
	assert(s.roads.is_empty())
	var planned=g.road_preview_to(s.hq_flag).duplicate()
	await shot("Wegvorschau")
	g.click(s.hq_flag)
	assert(s.roads.size()==1 and s.roads[0].path==planned)
	g.build_overlay.update()
	assert(not mesh.is_visible_in_tree())
	print("FLAG_ROAD_PASS ",planned)
	g.focus=g.position_of(site.flag).lerp(g.position_of(site.p),.37)
	g.yaw=-.62
	g.zoom=4.
	g.update_camera()
	g.current_speed=1.
	var stages=[]
	for i in 1800:
		s.tick(.1)
		if not site.get("profession_tool",false):continue
		if s.revision!=g.previous_revision:g.rebuild(false)
		g.job_visual.animate(.1)
		var entry=g.job_visual.actors[2]
		if entry.phase=="enter" and stages.is_empty():
			assert(entry.actor.visible and not entry.dust.visible)
			stages.append("enter")
		if entry.phase=="sawing" and stages.size()==1 and site.progress>1.:
			assert(not entry.actor.visible and entry.dust.visible)
			stages.append("sawing")
			await shot("Saegestaub")
		if entry.phase=="boards" and stages.size()==2 and site.saw_return<.55:
			assert(entry.actor.visible and not entry.dust.visible and entry.payload.get_meta("units")==2)
			assert(site.pending.boards==2 and s.flags[site.flag].is_empty())
			var copy=preload("res://simulation.gd").new()
			assert(copy.load_state(s.state_dict().duplicate(true)))
			await shot("Bretter")
			for j in 8:
				s.tick(.1)
				copy.tick(.1)
			assert(copy.buildings==s.buildings and copy.flags==s.flags)
			assert(not site.pending.has("boards"))
			stages.append("boards")
			break
	assert(stages==["enter","sawing","boards"])
	print("SAW_PASS ",stages)
	g.menu_m7.front.shutdown_game()
