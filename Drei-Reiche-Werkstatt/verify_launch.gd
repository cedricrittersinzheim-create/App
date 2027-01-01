extends SceneTree
func _initialize():
	var s=preload("res://simulation.gd").new()
	assert(s.load_game("res://coast.save"))
	print(s.stock)
	print(preload("res://realms.gd").command(s,"explore"))
	quit()
