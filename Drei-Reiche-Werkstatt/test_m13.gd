extends SceneTree
func _initialize():
	run.call_deferred()
func run():
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.menu_m7.close_menu()
	await process_frame
	var pos=g.hud_m8.root.get_node("Ring_goods").get_global_rect().get_center()
	for down in [true,false]:
		var e=InputEventMouseButton.new()
		e.position=pos
		e.global_position=pos
		e.button_index=MOUSE_BUTTON_LEFT
		e.pressed=down
		root.push_input(e,true)
		await process_frame
	if not g.menu_m7.ledger.visible:
		push_error("Waren nicht geöffnet")
		quit(1)
		return
	print("M13_PASS Waren")
	g.menu_m7.front.shutdown_game()
