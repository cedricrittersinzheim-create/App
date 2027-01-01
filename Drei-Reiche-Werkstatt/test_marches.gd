extends "res://test_m5.gd"
func run():
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.menu_m7.close_menu()
	g.reset_world("alpine",2026,64)
	g.set_process(false)
	s=g.sim
	var id=build("guardhut")
	assert(id>0)
	var b=s.buildings[id]
	for i in 3000:
		s.tick(.1)
		if b.has("march_path"):break
	assert(b.has("march_path") and not b.occupied and s.stock.soldier==3)
	assert(b.march_path==s.walk_from_hq(b.flag))
	g.rebuild()
	g.job_visual.animate(.1)
	assert(g.job_visual.actors[-id].phase=="march")
	assert(s.save_game("user://march.save"))
	var copy=Sim.new()
	assert(copy.load_game("user://march.save"))
	for i in 500:
		s.tick(.1)
		copy.tick(.1)
		assert(s.buildings[id]==copy.buildings[id])
	assert(b.occupied and b.garrison.size()==2 and s.stock.soldier==2)
	g.job_visual.animate(.1)
	assert(not g.job_visual.actors.has(-id))
	for kind in ["tower","fortress"]:
		b.type=kind
		s.stock.soldier=10
		step(120)
		var cap=4 if kind=="tower" else 8
		assert(b.garrison.size()==cap and not b.has("march_path"))
	print("MARCH_PASS walking actor, save, arrival, capacities 2/4/8")
	quit()
