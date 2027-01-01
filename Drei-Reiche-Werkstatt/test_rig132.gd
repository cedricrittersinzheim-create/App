extends SceneTree
func _initialize():call_deferred("run")
func run():
	var n=preload("res://delivery.gd").fetch("alpine","bakery",true).instantiate()
	root.add_child(n)
	var a=preload("res://delivery.gd").play(n,"Arbeit").get_animation("Arbeit")
	for i in a.get_track_count():
		if a.track_get_type(i)==Animation.TYPE_ROTATION_3D:print(a.track_get_path(i),a.track_get_key_value(i,0))
	print("PASS")
	quit()
