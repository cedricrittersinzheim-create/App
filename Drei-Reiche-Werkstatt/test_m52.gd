extends SceneTree
const Hex=preload("res://hex_grid.gd")
func _initialize():call_deferred("run")
func run():
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.menu_m7.close_menu()
	g.reset_world("alpine",707,64)
	g.set_process(false)
	var c=g.council
	c.begin_lesson()
	assert(c.instruction.text.begins_with("1"))
	g.selection="wood"
	c.update_lesson()
	assert(c.instruction.text.begins_with("2"))
	var a=preload("res://ai_controller.gd").new()
	a.ai=g.sim
	assert(a.try_build("wood"))
	c.update_lesson()
	assert(c.instruction.text.begins_with("3"))
	for j in 1600:g.sim.tick(.1)
	c.update_lesson()
	assert(c.instruction.text.begins_with("4"))
	var net=g.menu_m7.front.network
	net.host=true
	net.partner=42
	var s=g.sim
	var b=s.buildings[2]
	var cell=net.View.packed_cell(b.p)
	net.receive(42,["pause",float(cell),0.])
	assert(b.paused)
	net.cooldown=0
	net.receive(42,["council",4.,0.])
	assert(not c.R.state(s).training)
	var added:=false
	for p in Hex.range_cells(s.start,6):
		if s.flag_reason(p)!="" or s.road_cells.has(p):continue
		if g.route_between(s,[s.hq_flag],p).is_empty():continue
		var point=float(net.View.packed_cell(p))
		net.cooldown=0
		net.receive(42,["flag",point,0.])
		assert(s.flags.has(p))
		net.cooldown=0
		net.receive(42,["road",float(net.View.packed_cell(s.hq_flag)),point])
		assert(not s.route(s.hq_flag,p).is_empty())
		added=true
		break
	assert(added)
	net.stop()
	var path="user://slot_m52_check.save"
	assert(c.save_safe(path))
	s.stock.grain+=1
	assert(c.save_safe(path))
	g.load_saved_world(path)
	assert(g.sim!=s and g.sim.stock==s.stock)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("M52_PASS tutorial, LAN authority, flag, road, council, pause and save replacement")
	g.menu_m7.front.shutdown_game()
