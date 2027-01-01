extends SceneTree
func _initialize():call_deferred("run")
func run():
	var player:=AudioStreamPlayer.new()
	root.add_child(player)
	var wave:=AudioStreamWAV.new()
	wave.mix_rate=22050
	wave.loop_mode=AudioStreamWAV.LOOP_FORWARD
	wave.loop_end=22050
	var bytes:=PackedByteArray()
	bytes.resize(44100)
	wave.data=bytes
	player.stream=wave
	player.play()
	await create_timer(.8).timeout
	print("mix ",AudioServer.get_time_since_last_mix()," playback ",player.get_playback_position())
	player.stop()
	player.stream=null
	player.queue_free()
	await create_timer(.8).timeout
	print("mix ",AudioServer.get_time_since_last_mix())
	quit()
