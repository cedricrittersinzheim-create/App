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
	var ap=build_near(c.ai,c,"tower",c.ai.start+Vector2i(6,4))
	var helper=AI.new()
	helper.ai=p
	var hp=build_near(p,helper,"tower",p.start+Vector2i(-7,-3))
	step(p,c,3500)
	var post=p.buildings[hp]
	var enemy=c.ai.buildings[ap]
	var hud=g.hud_m8
	assert(post.garrison.size()==4 and enemy.garrison.size()==4)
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
	var soldier=post.garrison.back()
	soldier.hp=53
	soldier.rank=2
	hud.withdraw.pressed.emit()
	step(p,c,1)
	assert(post.garrison.size()==3 and post.march_home and post.march_unit.id==soldier.id)
	var copy=Sim.new()
	assert(copy.load_state(p.state_dict().duplicate(true)))
	assert(copy.buildings[hp].guard_goal==3 and copy.buildings[hp].march_unit.hp==53)
	step(p,c,300)
	assert(post.garrison.size()==3 and not post.has("march_path"))
	hud.update(1.)
	hud.reinforce.pressed.emit()
	step(p,c,1)
	assert(not post.march_home and post.march_unit.id==soldier.id)
	g.focus=g.position_of(post.p)
	g.update_camera()
	g.rebuild()
	hud.update(1.)
	await shot("Besatzung")
	step(p,c,300)
	assert(post.garrison.size()==4 and post.garrison.back().hp==53 and post.garrison.back().rank==2)
	hud.update(1.)
	assert("Rang 2   1" in hud.roster.text)
	post.garrison.back().hp=100
	post.garrison.back().rank=1
	print("GUARD_PASS withdrawal, saved march, reinforcement, rank and health")
	g.focus=g.position_of(enemy.flag)+Vector3(0,0,.7)
	g.update_camera()
	g.click(enemy.p)
	hud.update(1.)
	assert(hud.attack_row.visible and hud.strike.text=="Angreifen" and c.battles.is_empty())
	await shot("Angriffsziel")
	hud.strike.pressed.emit()
	assert(c.battles.size()==1)
	c.advance_battles(.4)
	g.rebuild()
	g.rival_visual.rebuild()
	g.rival_visual.animate(.1)
	assert(g.rival_visual.swords.size()==8)
	c.advance_battles(90.)
	c.advance_battles(1.4)
	assert(c.battles[0].state=="duel")
	for u in enemy.garrison:assert(u.hp<100)
	for u in c.battles[0].units:assert(u.hp<100)
	g.rebuild()
	g.rival_visual.rebuild()
	g.rival_visual.animate(.1)
	hud.update(1.)
	assert(g.rival_visual.swords.size()==8)
	await shot("Schlachtfeld")
	c.advance_battles(90.)
	assert(c.battles.is_empty())
	hud.messages.show()
	hud.refresh_history()
	assert(hud.history.get_child_count()>0)
	hud.history.get_child(0).pressed.emit()
	assert(not hud.messages.visible and g.focus.distance_to(Vector3(g.position_of(enemy.p).x,0,g.position_of(enemy.p).z))<.01)
	print("HISTORY_PASS battle location")
	# Force a lost home post and supply a second watchtower to retake it.
	var backup=build_near(p,helper,"tower",p.start+Vector2i(4,4))
	assert(backup>0)
	var other=p.buildings[backup]
	other.done=true
	other.garrison=[p.new_soldier(2),p.new_soldier(2)]
	other.occupied=true
	post.garrison=[]
	post.occupied=false
	post.captured=true
	c.ai.enemy_posts[post.p]={"p":post.p,"owner":1,"radius":4.,"garrison":[c.ai.new_soldier()],"burned":false}
	g.click(post.p)
	hud.update(1.)
	assert(hud.strike.text=="Zurückerobern" and hud.attack_row.visible)
	hud.strike.pressed.emit()
	assert(c.battles.size()==1 and c.battles[0].reclaim)
	c.advance_battles(90.)
	c.advance_battles(90.)
	assert(post.occupied and not post.get("captured",false) and post.garrison.size()==2 and not c.ai.enemy_posts.has(post.p))
	var mine=-1
	for cell in Hex.range_cells(p.start,8):
		var tile=p.tiles[cell]
		if tile.water or p.occupied.has(cell) or tile.ore!="":continue
		tile.ore="coal"
		tile.known=true
		tile.reserve=17
		if p.placement("coal",cell,0)=="":
			mine=p.place("coal",cell,0)
			break
		tile.ore=""
	assert(mine>0)
	var pit=p.buildings[mine]
	var t=p.tiles[pit.p]
	pit.done=true
	g.rebuild()
	g.focus=g.position_of(pit.p)
	g.update_camera()
	g.click(pit.p)
	hud.update(1.)
	assert(hud.roster.visible and hud.roster.text=="Kohle   ·   17 Einheiten übrig")
	await shot("Kohlevorrat")
	t.reserve=0
	hud.update(1.)
	assert("Erschöpft" in hud.detail_head.text and "0 Einheiten" in hud.roster.text)
	t.known=false
	assert(hud.deposit(pit.p)=="")
	print("FIELD_PASS target, four simultaneous pairs, eight actors, recapture, known deposit")
	g.menu_m7.front.shutdown_game()
