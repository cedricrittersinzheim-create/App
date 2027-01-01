extends SceneTree
const Sim=preload("res://simulation.gd")
const Hex=preload("res://hex_grid.gd")
func _initialize():call_deferred("run")
func run():
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.open_trial()
	g.set_process(false)
	var s=g.sim
	var farm:Dictionary
	for b in s.buildings.values():
		if b.type=="farm" and b.done:farm=b
	g.click(farm.p)
	for goal in [10,25,50,0]:
		g.site_action(KEY_G)
		assert(farm.goal==goal)
		for count in [goal-1,goal,goal+1]:
			s.stock.grain=maxi(0,count)
			assert(s.at_goal(farm,s.catalogue.farm)==(goal>0 and count>=goal))
	print("M19_PASS")
	var view=g.menu_m7.minimap
	view.refresh()
	view.map_transform=view.make_transform()
	for p in [Vector2i.ZERO,s.start,Vector2i(s.size-1,s.size-1)]:
		var w=Hex.world(p)
		var dest=Vector3(w.x,0,w.y)
		g.zoom_anchor_active=true
		assert(view.focus_from_point(view.world_to_map(dest)))
		assert(g.focus.is_equal_approx(dest) and not g.zoom_anchor_active)
	var old=g.focus
	assert(not view.focus_from_point(Vector2(-1,-1)) and g.focus==old)
	print("M76_PASS")
	for quality in range(3):
		g.landscape.density=quality
		for slow in [true,false]:
			g.frame_average=.06 if slow else .015
			g.update_weather(.016)
			assert(g.reduced_load==slow)
			var low=quality==0 or (quality==1 and slow)
			assert(is_equal_approx(root.scaling_3d_scale,.76 if low else 1.))
			assert(root.msaa_3d==(Viewport.MSAA_DISABLED if low else Viewport.MSAA_2X))
	print("M84_PASS")
	g.reset_world("river",707,64,true,"")
	s=g.sim
	var plan=preload("res://ai_controller.gd").new()
	plan.ai=s
	assert(plan.try_build("wood"))
	farm=s.buildings[2]
	g.click(farm.p)
	g.site_action(KEY_X)
	assert(s.buildings.has(farm.id) and g.removal_time>Time.get_ticks_msec())
	g.removal_time=-1
	g.site_action(KEY_X)
	assert(s.buildings.has(farm.id))
	g.site_action(KEY_X)
	assert(not s.buildings.has(farm.id))
	var t=Sim.new()
	t.setup("river",707,64)
	var a=t.hq_flag
	var b1=a+Vector2i.RIGHT
	var c=a+Vector2i.DOWN
	for p in [b1,c]:t.flags[p]=[]
	for path in [[a,b1],[a,c],[c,b1]]:t.roads.append(t.new_road(path))
	t.graph.rebuild(t.roads)
	assert(t.remove_link(0)=="Weg entfernt")
	assert(t.route(a,b1)==[0,1])
	print("M18_PASS")
	t.setup("river",707,64)
	t.set_meta("cycle",true)
	t.growth_clock=599.95
	t.tick(.1)
	assert(t.get_meta("winter"))
	assert(t.save_game("user://cycle-test.save"))
	var u=Sim.new()
	assert(u.load_game("user://cycle-test.save"))
	assert(u.get_meta("cycle") and u.get_meta("winter"))
	u.growth_clock=1199.95
	u.tick(.1)
	assert(not u.get_meta("winter"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://cycle-test.save"))
	print("M62_PASS")
	quit()
