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
	g.reset_world("alpine",2026,64)
	g.current_speed=0.
	g.set_process(false)
	var s=g.sim
	for p in s.cells(s.start+Vector2i(-7,-1),Vector2i(12,7)):
		s.tiles[p].trees=0
		s.tiles[p].water=false
		s.tiles[p].ore=""
		s.tiles[p].rock=false
		s.tiles[p].height=0.
	var path=[]
	for i in 6:path.append(s.hq_flag-Vector2i(i,0))
	assert(s.add_flag(path.back()) and s.connect_road(path))
	var pos=path[5]-Vector2i(0,2)
	assert(s.place("barracks",pos,0)==2)
	s.stock.coins=1
	s.stock.weapons=4
	s.stock.shield=4
	s.stock.beer=4
	var b=s.buildings[2]
	for i in 3000:
		s.tick(.1)
		if b.done and b.get("stationed",[]).size()>=2 and b.stationed[0].rank==2:break
	assert(b.done and b.stationed[0].rank==2)
	g.rebuild()
	g.focus=g.position_of(pos)+Vector3(1,0,1.7)
	g.zoom=6.
	g.update_camera()
	g.update_weather(0.)
	g.selection="inspect"
	g.click(pos)
	var hud=g.hud_m8
	hud.update(2.)
	assert(hud.card.visible and hud.tear.visible)
	assert(hud.roster.visible and ("Rang 1   %d"%(b.stationed.size()-1)) in hud.roster.text and "Rang 2   1" in hud.roster.text)
	var snapshot=preload("res://simulation.gd").new()
	assert(snapshot.load_state(s.state_dict().duplicate(true)))
	assert(snapshot.buildings[2].stationed==b.stationed)
	var test_site=snapshot.buildings[2]
	test_site.goal=snapshot.available_reserve()
	assert(snapshot.at_goal(test_site,snapshot.catalogue.barracks))
	test_site.goal+=1
	assert(not snapshot.at_goal(test_site,snapshot.catalogue.barracks))
	test_site.stock={}
	test_site.requested={}
	test_site.working=false
	assert("Waffen" in hud.site_feedback(snapshot,test_site,snapshot.catalogue.barracks,true))
	print("FEEDBACK_PASS reserve and missing production inputs")
	print("ROSTER_PASS ",hud.roster.text)
	g.menu_m7.minimap.refresh()
	await shot("Kaserne")
	assert(hud.troops_button.visible)
	hud.troops_button.pressed.emit()
	assert(hud.troops.visible and hud.troops.counts[0].text==str(b.stationed.size()-1) and hud.troops.counts[1].text=="1")
	await shot("Soldaten")
	var army=b.stationed.duplicate(true)
	army[0].hp=37
	hud.troops.refresh(s,{"type":"hq","veterans":[army[0]]})
	assert(hud.troops.totals[1].text=="37 / 100")
	hud.troops.refresh(s,{"type":s.military.garrisons.keys()[0],"garrison":army})
	assert(hud.troops.counts[1].text=="1" and hud.troops.totals[1].text=="37 / 100")
	assert(hud.close_popups())
	hud.update(1.)
	for i in 1200:s.tick(.1)
	hud.update(1.)
	assert("fehlt" in hud.hint.text)
	await shot("Engpass")
	hud.tear.pressed.emit()
	assert(s.buildings.has(2))
	assert("Rückgewinnung" in g.action_notice and not s.salvage(b).is_empty())
	hud.tear.pressed.emit()
	assert(not s.buildings.has(2) and not s.occupied.has(pos) and not s.professions.has(2))
	assert(s.placement("barracks",pos,0)=="")
	var m=g.menu_m7
	m.campaign=m.chapters[0]
	m.campaign_active=true
	m.last_mission_key=""
	m.campaign_complete=false
	m.update_mission()
	m.goal_button.pressed.emit()
	hud.update(1.)
	assert(m.mission_panel.visible and not hud.detail_panel.visible)
	await shot("Missionsziele")
	assert(hud.close_popups() and not m.mission_panel.visible)
	g.click(s.start)
	hud.update(1.)
	assert(hud.goods_grid.visible)
	await shot("Vorratskammer")
	hud.tabs.get_child(2).pressed.emit()
	hud.update(1.)
	assert(hud.hq_slots.hammer[0].visible and not hud.hq_slots.wood[0].visible)
	await shot("Werkzeuge")
	hud.open_gallery(0)
	await shot("Bauauswahl")
	hud.close_gallery()
	print("CARD_PASS ",hud.detail_head.text)
	g.menu_m7.front.shutdown_game()
