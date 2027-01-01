extends "res://test_m5.gd"
func run():
	s.setup("alpine",2026,64)
	var id=build("guardhut")
	step(200)
	var b=s.buildings[id]
	assert(b.garrison.size()==2)
	var guard=b.garrison[0]
	guard.hp=17
	guard.rank=2
	assert(s.dismantle(id).begins_with("Gebäude entfernt"))
	var new_id=build("guardhut")
	step(200)
	var restored=s.buildings[new_id].garrison[0]
	assert(restored.id==guard.id and restored.hp==17 and restored.rank==2)
	print("VETERAN_PASS rank, HP, ID across removal and redeployment")
	var home=s.buildings[new_id]
	s.set_guard_goal(home,0)
	step(100)
	assert(not home.occupied and home.garrison.is_empty())
	s.set_guard_goal(home,1)
	s.tick(.1)
	assert(home.has("march_path"))
	s.set_guard_goal(home,0)
	step(100)
	assert(home.garrison.is_empty() and not home.has("march_path"))
	print("EMPTY_PASS empty guardhut and reversed reinforcement")
	quit()
