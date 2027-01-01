extends SceneTree
func _initialize():call_deferred("run")
func settle(game):
	for i in range(120):game.advance_zoom(.025)
func key(code:int,unicode:int=0):
	var e=InputEventKey.new()
	e.pressed=true;e.keycode=code;e.unicode=unicode
	return e
func run():
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.set_process(false)
	var mouse:=Vector2(1030,480)
	var anchor:Vector3=game.zoom_ground_hit(mouse)
	var event=InputEventMagnifyGesture.new()
	event.position=mouse;event.factor=1.25
	game._unhandled_input(event)
	assert(is_equal_approx(game.target_zoom,34.0/1.25))
	settle(game)
	assert(absf(game.zoom-game.target_zoom)<.001)
	assert(game.zoom_ground_hit(mouse).distance_to(anchor)<.002)
	event.factor=.8
	game._unhandled_input(event)
	settle(game)
	assert(is_equal_approx(game.zoom,34.0))
	assert(game.zoom_ground_hit(mouse).distance_to(anchor)<.002)
	print("PASS magnify 1.25/.8 true zoom direction and cursor ground anchor <.002 world units")
	var pan=InputEventPanGesture.new()
	pan.position=mouse;pan.delta=Vector2(0,-1)
	game._unhandled_input(pan)
	var after_pan:float=game.target_zoom
	assert(after_pan<34)
	var wheel=InputEventMouseButton.new()
	wheel.pressed=true;wheel.button_index=MOUSE_BUTTON_WHEEL_UP;wheel.position=mouse
	game._unhandled_input(wheel)
	assert(game.target_zoom==after_pan)
	game.last_scroll_ms=-10000
	game._unhandled_input(wheel)
	assert(game.target_zoom<after_pan)
	var last:float=game.target_zoom
	pan.delta=Vector2(0,1)
	game._unhandled_input(pan)
	assert(game.target_zoom>last)
	print("PASS two-finger scroll, separate mouse wheel; duplicate same scroll ignored")
	var z:float=game.target_zoom
	game._unhandled_input(key(KEY_PLUS,43))
	assert(game.target_zoom<z)
	z=game.target_zoom
	game._unhandled_input(key(KEY_KP_SUBTRACT))
	assert(game.target_zoom>z)
	z=game.target_zoom
	game._unhandled_input(key(KEY_KP_ADD))
	assert(game.target_zoom<z)
	game.seed_box.get_line_edit().grab_focus()
	await process_frame
	z=game.target_zoom
	game._unhandled_input(key(KEY_PLUS,43))
	assert(game.target_zoom==z)
	game.seed_box.get_line_edit().release_focus()
	game.zoom_in_button.pressed.emit()
	assert(game.target_zoom<z)
	z=game.target_zoom
	game.zoom_out_button.pressed.emit()
	assert(game.target_zoom>z)
	print("PASS plus/minus, keypad, text-entry protection and two actual UI buttons")
	for i in range(80):game.zoom_in_button.pressed.emit()
	assert(game.target_zoom==8)
	for i in range(80):game.zoom_out_button.pressed.emit()
	assert(game.target_zoom==180)
	game._unhandled_input(key(KEY_R))
	assert(game.target_zoom==34 and not game.zoom_anchor_active)
	var rot:int=game.rotation_index
	game._unhandled_input(key(KEY_T))
	assert(game.rotation_index==(rot+1)%6)
	print("PASS 8–180 zoom bounds, camera reset and building rotation shortcut")
	assert(ProjectSettings.get_setting("application/config/custom_user_dir_name")=="Drei-Reiche-Werkstatt")
	assert(game.sim.SAVE_VERSION==58)
	assert(ProjectSettings.get_setting("application/config/name")=="Drei Reiche · Werkstatt · Küstenreiche")
	print("PASS compatible save format and isolated user-data namespace")
	print("M5_1_TRACKPAD_PASS")
	quit()
