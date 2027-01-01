extends "res://long26.gd"
func run():
	var player=Sim.new()
	player.setup("river",2026,64)
	var c=AI.new()
	c.setup(player,"hard")
	var builder=AI.new()
	builder.ai=player
	assert(builder.try_build("wood"))
	step(player,c,12000)
	verify(player,c)
	var file="user://abnahme-partie.save"
	assert(player.save_game(file,{"opponent":c.state()}))
	var other=Sim.new()
	assert(other.load_game(file))
	var restored=AI.new()
	assert(restored.restore(other,other.saved_extras.opponent))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	assert(other.stock==player.stock and other.simulation_ticks==12000)
	print("MIDGAME ",other.simulation_ticks," deliveries ",other.receipts.size())
	var rules=preload("res://realms.gd")
	assert(rules.state(other).result=="")
	while other.simulation_ticks<int(other.military.deadline_ticks) and rules.state(other).result=="":
		step(other,restored,10)
	verify(other,restored)
	var result=rules.state(other).result
	assert(result in ["Sieg","Niederlage","Unentschieden"])
	assert(rules.state(restored.ai).result=={"Sieg":"Niederlage","Niederlage":"Sieg","Unentschieden":"Unentschieden"}[result])
	print("MATCH_PASS ",result," ticks ",other.simulation_ticks)
	quit()
