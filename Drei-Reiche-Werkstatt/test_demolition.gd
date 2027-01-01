extends "res://test_m5.gd"
func run():
	s.setup("alpine",2026,64)
	var id=build("barracks")
	var site=s.buildings[id]
	for i in 200:
		s.tick(.1)
		if not s.roads[0].cargo.is_empty():break
	assert(s.crew.has(id) and not s.roads[0].cargo.is_empty())
	assert(s.dismantle(id).begins_with("Gebäude entfernt"))
	assert(s.roads.is_empty() and not s.flags.has(site.flag) and not s.crew.has(id) and s.flags[s.hq_flag].is_empty())
	assert(s.placement(site.type,site.p,site.rot)=="")
	print("CLEAN_PASS building, cargo, crew, flag, free footprint")
	for kind in ["wood","tower"]:
		id=build(kind)
		assert(id>0)
		site=s.buildings[id]
		for i in 4000:
			s.tick(.1)
			if site.has("job") or site.occupied:break
		assert(site.has("job") or site.occupied)
		assert(s.dismantle(id).begins_with("Gebäude entfernt"))
		assert(not s.flags.has(site.flag) and not s.professions.has(id) and not s.job_claims.values().has(id))
		step(10)
		print("CLEAN_PASS ",kind)
	assert(s.salvage({"build_spent":{}})=={})
	assert(s.salvage({"build_spent":{"boards":1}})=={"boards":1})
	assert(s.salvage({"build_spent":{"boards":3,"stone":2}})=={"boards":1,"stone":1})
	for ruined in [false,true]:
		id=build("tower")
		assert(id>0)
		site=s.buildings[id]
		site.build_spent={"boards":3,"stone":2}
		site.stock={"boards":1}
		var before=s.stock.duplicate()
		assert(s.dismantle(id,ruined).begins_with("Gebäude entfernt"))
		assert(s.stock.boards==before.boards+(0 if ruined else 2))
		assert(s.stock.stone==before.stone+(0 if ruined else 1))
		assert(not s.dismantle(id).begins_with("Gebäude entfernt"))
	print("SALVAGE_PASS partial, rounding, loose stock, destruction, no double credit")
	quit()
