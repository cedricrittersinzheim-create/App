extends SceneTree
var g
func _initialize():call_deferred("run")
func shot(label):
	if DisplayServer.get_name()=="headless" or OS.get_environment("DR_SHOTS")=="":return
	for i in 6:await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(OS.get_environment("DR_SHOTS")+"/"+label+".png")==OK)
func run():
	g=load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.menu_m7.close_menu()
	g.set_process(false)
	var checked=0
	for c in ["alpine","highland","river"]:
		g.reset_world(c,2026,64)
		var s=g.sim
		g.current_speed=1.
		g.zoom=5.
		g.yaw=-.48
		g.focus=g.position_of(s.hq_flag)+Vector3(.32,0,-.8)
		g.update_camera()
		g.update_weather(0.)
		g.rebuild()
		g.hud_m8.update(2.)
		for i in 3:
			var person=preload("res://worker.gd").new()
			g.world.add_child(person)
			person.setup(c,Color.WHITE)
			person.set_profession(["builder","soldier","wood"][i])
			person.working=i==2
			var loc=g.position_of(s.hq_flag)+Vector3(-1.25+i*.85,0,.47)
			loc.y=g.landscape.sample(loc.x,loc.z)+.03
			person.animate(loc,Vector3.BACK,.1,0.,false)
			assert(person.costume and person.player and person.player.current_animation==("Arbeit" if i==2 else "Stehen"))
		await shot({"alpine":"Alpenbund","highland":"Hochlandclans","river":"Flussreich"}[c])
		for k in s.catalogue:
			if k=="hq":continue
			var mock={"id":123,"type":k,"p":s.start,"rot":0,"flag":s.hq_flag,"occupied":false,"stock":{},"requested":{},"pending":{},"done":true,"progress":0.}
			g.hud_m8.site_card(s,mock,s.catalogue[k],true)
			mock.done=false
			g.hud_m8.site_card(s,mock,s.catalogue[k],false)
			checked+=1
		print("RENDER_PASS ",c)
	assert(checked==110)
	print("VIEWS_PASS 110 cards, 3 headquarters, 9 characters")
	g.menu_m7.front.shutdown_game()
