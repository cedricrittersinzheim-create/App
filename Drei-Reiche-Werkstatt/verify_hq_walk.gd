extends "res://test_m4.gd"
var g
func capture(label):
	for i in 8:await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(OS.get_environment("DR_SHOTS")+"/"+label+".png")==OK)
func run():
	g=load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.menu_m7.close_menu()
	g.reset_world("alpine",2026,64)
	g.current_speed=0.
	g.cancel_tool()
	s=g.sim
	var id=build("wood",s.start+Vector2i(-5,1))
	assert(id>0)
	var b=s.buildings[id]
	g.focus=g.position_of(s.start).lerp(g.position_of(b.p),.5)
	g.zoom=8.
	g.target_zoom=8.
	g.update_camera()
	s.tick(.1)
	g.rebuild()
	for i in 16:s.tick(.1)
	assert(b.has("crew_path"))
	await capture("Bauarbeiter")
	for i in 1800:
		s.tick(.1)
		if b.has("staff_path") and b.staff_step>=2.:break
	assert(b.has("staff_path"))
	g.rebuild(false)
	await capture("Holzfaeller")
	assert(g.job_visual.actors[id].phase=="approach")
	print("RENDER_PASS ",b.staff_step," ",b.staff_path)
	g.menu_m7.front.shutdown_game()
