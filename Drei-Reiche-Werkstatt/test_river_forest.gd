extends "res://test_m4.gd"
func run():
	s.setup("river",2026,64)
	var id=build("wood")
	assert(id>0)
	var b=s.buildings[id]
	var planted=false
	for i in 5000:
		s.tick(.1)
		if not s.saplings.is_empty():
			var q=s.saplings.keys()[0]
			assert(s.tiles[q].trees==0)
			b.paused=true
			var copy=Sim.new()
			assert(copy.load_state(s.state_dict().duplicate(true)))
			for j in 310:copy.tick(.1)
			assert(copy.tiles[q].trees>0)
			planted=true
			break
	assert(planted)
	print("RIVER_FOREST_PASS")
	quit()
