extends SceneTree
func _initialize():call_deferred("run")
func tap(control):
	var pos=control.get_global_rect().get_center()
	for down in [true,false]:
		var event=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT
		event.position=pos
		event.global_position=pos
		event.pressed=down
		root.push_input(event,true)
		await process_frame
	await process_frame
func run():
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	var m=g.menu_m7
	m.open_menu()
	await process_frame
	assert(root.disable_3d)
	var t=g.sim.simulation_ticks
	for key in ["EINSTELLUNGEN","LOBBY","CREDITS","SPIEL BEENDEN"]:
		await tap(m.front.find_child(key,true,false))
		assert(m.front.sheet.visible)
		m.front.home()
		await process_frame
	assert(g.sim.simulation_ticks==t)
	await tap(m.front.find_child("EINZELSPIELER",true,false))
	assert(m.menu_panel.visible)
	await tap(m.mode_buttons.campaign)
	await tap(m.start_button)
	assert(not root.disable_3d and m.campaign_active and not m.open_flag)
	for n in range(10):await process_frame
	if DisplayServer.get_name()!="headless":
		if AudioServer.get_time_since_last_mix()<.5:
			assert(m.front.music.playing)
			print("MUSIC_PLAYING")
		else:
			assert(m.front.music.stream!=null and not m.front.music.playing)
			print("AUDIO_STALLED_SAFE")
		root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../M52-Test/Spielstart.png"))
	print("M26_PASS")
	m.front.shutdown_game()
