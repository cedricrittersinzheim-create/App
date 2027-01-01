extends SceneTree
func _initialize():call_deferred("run")
func run():
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.open_trial()
	g.current_speed=0.
	var s=g.sim
	assert(s.buildings.size()==12 and s.roads.size()==11)
	var tower:Dictionary
	var farm:Dictionary
	for b in s.buildings.values():
		if b.type=="tower":tower=b
		if b.type=="farm" and b.done:farm=b
	assert(tower.done and tower.occupied and not farm.is_empty())
	g.click(farm.p)
	g.site_action(KEY_G)
	assert(farm.goal==10)
	s.stock.grain=20
	assert(s.at_goal(farm,s.catalogue.farm))
	g.click(tower.p)
	g.site_action(KEY_G)
	assert(tower.get("fortifying",false))
	var works:=false
	for i in range(1600):
		s.tick(.1)
		if i==100:assert(not farm.working)
		if i==110:farm.goal=0
		if farm.working:
			g.job_visual.animate(.1)
			works=g.job_visual.actors.has(farm.id)
	print("fort ",tower.get("fortified",false)," worker ",works)
	assert(tower.get("fortified",false) and works)
	assert(g.save_current_world("user://regression20.save"))
	g.load_saved_world("user://regression20.save")
	assert(g.sim.buildings[tower.id].fortified)
	assert(g.sim.dismantle(1)=="Hauptquartier geschützt")
	var fresh=preload("res://simulation.gd").new()
	fresh.setup("river",707,64)
	var plan=preload("res://ai_controller.gd").new()
	plan.ai=fresh
	assert(plan.try_build("wood"))
	assert(fresh.remove_link(0)!="Weg entfernt")
	assert(fresh.dismantle(2).begins_with("Gebäude entfernt"))
	assert(fresh.flags.has(fresh.hq_flag) and fresh.flags.size()==1)
	assert(fresh.roads.is_empty() and fresh.road_cells.is_empty())
	for fortified in [false,true]:
		var controller=preload("res://ai_controller.gd").new()
		controller.human=preload("res://simulation.gd").new()
		assert(controller.human.load_game("res://probe_m20.save"))
		controller.ai=preload("res://simulation.gd").new()
		controller.ai.setup("highland",707,64)
		var post:Dictionary=controller.human.buildings[tower.id]
		post.garrison=[{"id":900,"rank":1}]
		post.fortified=fortified
		controller.battles=[{"side":2,"id":1,"target":post.id,"state":"duel","duel":0.,"units":[{"id":901,"rank":1}]}]
		controller.advance_battles(60.)
		assert(controller.events.back().type==("repelled" if fortified else "capture"))
	print("M20_PASS")
	quit()
