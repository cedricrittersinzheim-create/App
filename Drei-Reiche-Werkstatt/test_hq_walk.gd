extends "res://test_m4.gd"
func run():
	s.setup("alpine",2026,64)
	s.stock.hammer=2
	var sites=[build("wood"),build("well"),build("farm")]
	assert(not sites.has(-1))
	s.tick(.1)
	assert(s.crew.size()==2 and s.stock.hammer==0)
	for id in sites:
		var b=s.buildings[id]
		if s.crew.has(id):assert(b.crew_path.front()==s.start+Vector2i(0,1))
		for k in s.catalogue[b.type].cost:
			assert(b.requested.get(k,0)+b.waiting.get(k,0)==s.catalogue[b.type].cost[k])
	assert(s.remove_link(0)!="Weg entfernt")
	print("SUPPLY_PASS three sites, two hammers, all costs ordered in first tick")
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.set_process(false)
	g.reset_world("alpine",2026,64)
	g.job_visual.sim=s
	var saw=false
	for i in 2000:
		s.tick(.1)
		var b=s.buildings[sites[0]]
		if b.has("staff_path"):
			assert(b.staff_path.front()==s.start+Vector2i(0,1) and b.staff_path.back()==b.flag)
			assert(not b.has("job") and not b.get("profession_tool",false))
			g.job_visual.animate(.1)
			assert(g.job_visual.actors[b.id].phase=="approach")
			var copy=Sim.new()
			assert(copy.load_state(s.state_dict().duplicate(true)))
			var actor=g.job_visual.actors[b.id].actor
			var initial=actor.position
			for j in 5:
				s.tick(.1)
				copy.tick(.1)
				g.job_visual.animate(.1)
			assert(initial.distance_to(actor.position)>.1)
			assert(s.buildings==copy.buildings and s.stock==copy.stock)
			saw=true
			break
	assert(saw)
	step(180)
	for id in sites:assert(s.buildings[id].done)
	assert(s.stock.hammer==2 and s.crew.is_empty())
	print("STAFF_PASS walking, arrival, reload and returned hammers")
	quit()
