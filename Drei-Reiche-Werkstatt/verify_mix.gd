extends SceneTree
func _initialize():call_deferred("run")
func peak(capture:AudioEffectCapture)->float:
	var value:=0.
	for frame in capture.get_buffer(capture.get_frames_available()):
		value=maxf(value,frame.length())
	return value
func run():
	var devices:=AudioServer.get_output_device_list()
	print("Devices ",devices)
	if "--speakers" in OS.get_cmdline_user_args():
		for device in devices:
			if "MacBook" in device and ("Speaker" in device or "Lautsprecher" in device):
				AudioServer.output_device=device
				break
		await create_timer(.6).timeout
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.open_trial()
	g.set_process(false)
	var music=g.menu_m7.front.music
	var sound=g.audio_controller
	sound.set_sfx(false,0.)
	music.enable(true)
	var capture:=AudioEffectCapture.new()
	capture.buffer_length=2.
	AudioServer.add_bus_effect(0,capture)
	await create_timer(.8).timeout
	var melody:=peak(capture)
	music.enable(false)
	await create_timer(.4).timeout
	capture.clear_buffer()
	await create_timer(.35).timeout
	var silence:=peak(capture)
	sound.set_sfx(true,.65)
	var p:Vector3=g.position_of(g.sim.start)
	sound.listener.global_position=p
	var started:bool=sound.play_effect("hammer",p+Vector3.RIGHT*.5)
	await create_timer(.6).timeout
	var effect:=peak(capture)
	AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1)
	print("Device ",AudioServer.output_device," mix age ",AudioServer.get_time_since_last_mix()," music ",melody," muted ",silence," hammer ",effect)
	if melody>.0001 and silence<.0001 and started and effect>.0001:print("MIX_PASS")
	else:print("MIX_INCOMPLETE")
	g.menu_m7.front.shutdown_game()
