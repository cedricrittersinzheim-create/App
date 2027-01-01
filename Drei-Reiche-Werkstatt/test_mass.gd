extends "res://test_m6_conflict.gd"
var g
func shot(label):
	g.menu_m7.minimap.refresh()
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
	var ap=build_near(c.ai,c,"fortress",c.ai.start+Vector2i(6,4))
	var helper=AI.new()
	helper.ai=p
	var hp=build_near(p,helper,"fortress",p.start+Vector2i(-7,-3))
	for side in [p,c.ai]:
		for res in ["boards","wood","stone","hammer","soldier","granite"]:side.stock[res]=30
	step(p,c,5500)
	var post=p.buildings[hp]
	var enemy=c.ai.buildings[ap]
	var hud=g.hud_m8
	assert(p.completions.front().cell==post.p)
	hud.refresh_history()
	hud.history.get_child(0).pressed.emit()
	assert(g.focus.x==g.position_of(post.p).x)
	var original=g.focus
	g.bookmark(1,true)
	g.focus=Vector3.ZERO
	g.bookmark(1,false)
	assert(g.focus==original)
	print("VIEWS_PASS completed fortress and bookmark")
	assert(post.garrison.size()==8 and enemy.garrison.size()==8)
	g.cancel_tool()
	g.rebuild()
	g.rival_visual.rebuild()
	g.focus=g.position_of(enemy.flag)+Vector3(0,0,.7)
	g.zoom=5.
	g.update_camera()
	g.update_weather(0.)
	g.click(post.p)
	hud.update(1.)
	assert(hud.guard_row.visible and hud.reinforce.disabled)
	assert(hud.fields[0][2].get_child(0).resource=="soldier")
	g.focus=g.position_of(enemy.flag)+Vector3(0,0,2.)
	g.zoom=10.
	g.update_camera()
	g.click(enemy.p)
	hud.update(1.)
	assert(hud.attack_row.visible and hud.strike.text=="Angreifen" and c.battles.is_empty())
	await shot("Festungsziel")
	hud.strike.pressed.emit()
	assert(c.battles.size()==1)
	c.advance_battles(.4)
	g.rebuild()
	g.rival_visual.rebuild()
	g.rival_visual.animate(.1)
	assert(g.rival_visual.swords.size()==16)
	c.advance_battles(90.)
	c.advance_battles(1.4)
	assert(c.battles[0].state=="duel")
	for u in enemy.garrison:assert(u.hp<100)
	for u in c.battles[0].units:assert(u.hp<100)
	g.rebuild()
	g.rival_visual.rebuild()
	g.rival_visual.animate(.1)
	hud.update(1.)
	assert(g.rival_visual.swords.size()==16)
	await shot("Festungsschlacht")
	c.advance_battles(90.)
	assert(c.battles.is_empty())
	print("MASS_PASS 8 pairs")
	g.menu_m7.front.shutdown_game()
