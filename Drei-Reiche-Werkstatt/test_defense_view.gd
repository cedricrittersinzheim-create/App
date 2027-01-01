extends "res://test_m6_conflict.gd"
var g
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
	g.reset_world("alpine",2026,64,true,"easy")
	g.set_process(false)
	var p=g.sim
	var c=g.rival_controller
	c.guest_controlled=true
	var ap=build_near(c.ai,c,"tower",c.ai.start+Vector2i(6,4))
	var helper=AI.new()
	helper.ai=p
	var hp=build_near(p,helper,"tower",p.start+Vector2i(-7,-3))
	step(p,c,3500)
	var post=p.buildings[hp]
	assert(post.garrison.size()==4 and c.launch(2,ap,hp,1)=="")
	for i in 2000:
		step(p,c,1)
		if post.garrison[0].hp<100:break
	assert(post.garrison[0].hp==65 and c.battles[0].units[0].hp==68)
	g.rebuild()
	g.rival_visual.rebuild()
	g.rival_visual.animate(.1)
	g.focus=g.position_of(post.p)+Vector3(1,0,1.8)
	g.zoom=7.
	g.update_camera()
	g.update_weather(0.)
	g.click(post.p)
	g.hud_m8.update(2.)
	await shot("Verteidigung")
	step(p,c,100)
	assert(c.events.back().type=="repelled" and post.garrison.size()==3 and post.occupied)
	print("DEFENSE_PASS one highlander vs four, three survive")
	g.menu_m7.front.shutdown_game()
