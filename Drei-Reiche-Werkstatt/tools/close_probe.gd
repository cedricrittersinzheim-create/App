extends SceneTree
func _initialize():call_deferred("run")
func run():
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	for i in 12:await process_frame
	assert(not auto_accept_quit)
	g.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	assert(g.menu_m7.front.closing)
	await g.tree_exited
	print("CLOSE_PASS")
