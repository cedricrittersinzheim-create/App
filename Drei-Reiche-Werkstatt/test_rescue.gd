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
	g.reset_world("alpine",2026,64,true,"easy")
	g.set_process(false)
	var p=g.sim
	var c=g.rival_controller
	c.guest_controlled=true
	var s=c.ai
	var origin=s.start+Vector2i(9,0)
	for cell in s.cells(origin-Vector2i(2,2),Vector2i(9,8)):
		for sim in [s,p]:
			sim.tiles[cell].trees=0
			sim.tiles[cell].water=false
			sim.tiles[cell].ore=""
			sim.tiles[cell].height=0.
			sim.tiles[cell].seen=true
	for entry in [["tower",origin],["well",origin+Vector2i(3,0)],["distillery",origin+Vector2i(2,2)]]:
		var loc:Vector2i=entry[1]
		var fp=s.footprint(entry[0],loc,0)
		s.flags[fp.flag]=[]
		s.reserved[fp.flag]=0
		var id=s.register_site(entry[0],loc,0)
		s.buildings[id].existing_flag=false
		s.buildings[id].done=true
	var tower=s.buildings[2]
	tower.occupied=true
	tower.garrison=[s.new_soldier()]
	c.battles=[{"side":1,"id":1,"target":2,"state":"duel","duel":0.,"units":[p.new_soldier(2)]}]
	c.advance_battles(2.2)
	assert(tower.captured and s.buildings[3].fire==120 and s.buildings[4].fire==120)
	p.stock.wood=0
	assert(p.rescue(3)=="Baumaterial fehlt")
	assert(p.rescue_cost(s.buildings[4]).is_empty())
	p.stock.wood=3
	var coins=p.stock.get("coins",0)
	var pos=s.buildings[3].p
	g.zoom=6.
	g.focus=g.position_of(pos)+Vector3(0,0,1.3)
	g.update_camera()
	g.update_weather(0.)
	g.rebuild()
	g.rival_visual.rebuild()
	g.click(pos)
	g.hud_m8.update(2.)
	assert(g.rescue_target==3 and not g.hud_m8.save_fire.disabled)
	await shot("Brand")
	g.hud_m8.save_fire.pressed.emit()
	assert(not s.buildings.has(3) and p.buildings[2].p==pos and p.buildings[2].done)
	assert(p.stock.wood==2 and p.stock.get("coins",0)==coins)
	assert(p.flags.has(p.buildings[2].flag) and not s.flags.has(p.buildings[2].flag))
	for i in 1199:s.tick(.1)
	assert(s.buildings.has(4))
	s.tick(.1)
	assert(not s.buildings.has(4))
	print("RESCUE_PASS 120s, active button, exclusive flag, wood, no coins, missing blueprint")
	g.menu_m7.front.shutdown_game()
