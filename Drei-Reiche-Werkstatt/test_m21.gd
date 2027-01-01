extends SceneTree
const Sim=preload("res://simulation.gd")
const AI=preload("res://ai_controller.gd")
func _initialize():call_deferred("run")
func run():
	var player=Sim.new()
	player.setup("alpine",2026,64)
	var c=AI.new()
	c.setup(player,"hard")
	assert(c.try_build("geo"))
	for i in range(1600):c.ai.tick(.1)
	assert(c.try_build("graniteMine"))
	for i in range(6000):c.ai.tick(.1)
	print("Granit ",c.ai.stock.get("granite",0))
	assert(c.ai.stock.get("granite",0)>=3)
	assert(c.try_build("fortress"))
	var helper=AI.new()
	helper.ai=player
	assert(helper.try_build("tower"))
	var a:Dictionary=c.ai.buildings[4]
	var h:Dictionary=player.buildings[2]
	for i in range(8000):
		player.tick(.1)
		c.ai.tick(.1)
	print("Posts ",a.occupied," ",h.occupied," ",a.get("garrison",[]).size())
	assert(a.occupied and h.occupied and a.garrison.size()>1)
	c.secure_frontier()
	assert(a.get("fortifying",false))
	# Four defenders would require emptying the only fortress. Keep one at home.
	c.ai.tiles[h.p].seen=true
	c.consider_attack()
	assert(c.battles.is_empty())
	player.set_guard_goal(h,3)
	for i in 500:player.tick(.1)
	assert(h.garrison.size()==3 and player.stock.soldier==1)
	c.ai.tiles[h.p].seen=false
	c.consider_attack()
	assert(c.battles.is_empty())
	c.ai.tiles[h.p].seen=true
	h.fortified=true
	c.consider_attack()
	assert(c.battles.is_empty())
	h.fortified=false
	var n:int=a.garrison.size()
	c.consider_attack()
	assert(c.battles.size()==1)
	var sent=c.battles[0].units.size()
	assert(sent==h.garrison.size() and a.garrison.size()==n-sent and a.occupied==(n>sent))
	c.consider_attack()
	assert(c.battles.size()==1)
	for i in range(1000):c.advance_battles(.1)
	assert(h.captured)
	print("M21_PASS")
	quit()
