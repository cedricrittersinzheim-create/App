extends SceneTree
func _initialize():call_deferred("run")
func run():
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.open_trial()
	g.current_speed=0.
	g.landscape.density=2
	g.rebuild()
	g.zoom=13.
	g.target_zoom=g.zoom
	g.update_camera()
	var seen:=[]
	for i in 4:
		var name=["Sonne","Wolken","Regen","Schnee"][i]
		g.sim.set_meta("winter",i==3)
		g.weather.set_mode(mini(2,i))
		for j in 35:
			g.update_weather(.15)
			await process_frame
		assert(g.weather.snowfall==(i==3))
		await RenderingServer.frame_post_draw
		var img=root.get_texture().get_image()
		var digest=hash(img.get_data())
		assert(digest not in seen)
		seen.append(digest)
		assert(img.save_png(OS.get_environment("DR_SHOTS")+"/"+name+"131.png")==OK)
		print(name," ",digest)
	print("WEATHER_PASS")
	g.menu_m7.front.shutdown_game()
