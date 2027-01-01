extends SceneTree
# Run with Godot without --headless for GPU measurement. This is a separate
# synthetic render load, not a playable settlement or economic stress claim.
const Worker=preload("res://worker.gd")
var g
var actors:Array=[]
var origins:Array=[]
var elapsed:=0.
var hud:Label
func _initialize():call_deferred("start")
func start():
	g=load("res://main.tscn").instantiate()
	root.add_child(g);await process_frame
	g.menu_m7.close_menu()
	g.reset_world("alpine",2026,128)
	g.set_process(false);g.set_process_unhandled_input(false)
	g.base_ui_layer.hide();g.menu_m7.hide()
	g.zoom=54.;g.target_zoom=54.;g.update_camera()
	g.current_speed=0.
	var container:=Node3D.new();g.add_child(container)
	var center:Vector3=g.focus
	var started:=Time.get_ticks_msec()
	for i in range(1000):
		var pos:=center+Vector3((i%40-20)*.69,0,(i/40-12)*.69)
		pos.y=g.landscape.sample(pos.x,pos.z)+.05
		var worker=Worker.new();container.add_child(worker)
		worker.setup(["alpine","highland","river"][i%3],Color("#97795f"))
		worker.position=pos;actors.append(worker);origins.append(pos)
	var after_workers:=Time.get_ticks_msec()
	for i in range(200):
		var pos:=center+Vector3((i%20-10)*1.62,0,(i/20-5)*1.62)
		pos.y=g.landscape.sample(pos.x,pos.z)+.015
		var b:Dictionary={"id":i+1000,"type":"farm","rot":i%6}
		var model=g.m8_buildings.instantiate(g,container,b,g.sim,pos,Vector3(1.44,.7,1.4))
		assert(model!=null)
	var layer:=CanvasLayer.new();g.add_child(layer);layer.layer=45
	hud=Label.new();hud.position=Vector2(20,15)
	hud.add_theme_color_override("font_color",Color.WHITE);hud.add_theme_color_override("font_shadow_color",Color.BLACK)
	hud.add_theme_constant_override("shadow_offset_x",2);hud.add_theme_constant_override("shadow_offset_y",2);layer.add_child(hud)
	print("M8_STRESS_SCENE: 1000 actor setup ",after_workers-started," ms, 200 models ",Time.get_ticks_msec()-after_workers," ms. Synthetic; no gameplay/save mutation.")
func _process(dt:float)->bool:
	measure()
	if not is_instance_valid(hud):return false
	elapsed+=dt
	if Input.is_key_pressed(KEY_ESCAPE):quit();return false
	if Input.is_key_pressed(KEY_Q):g.yaw-=dt
	if Input.is_key_pressed(KEY_E):g.yaw+=dt
	if Input.is_key_pressed(KEY_EQUAL) or Input.is_key_pressed(KEY_PLUS):g.zoom=maxf(8.,g.zoom-dt*20.)
	if Input.is_key_pressed(KEY_MINUS):g.zoom=minf(180.,g.zoom+dt*20.)
	g.update_camera();g.update_weather(dt)
	for i in range(actors.size()):
		var pos:Vector3=origins[i]+Vector3(sin(elapsed*.7+i)*.16,0,cos(elapsed*.7+i)*.16)
		actors[i].visible=g.m8_visible(pos)
		if actors[i].visible:actors[i].animate(pos,Vector3(cos(elapsed*.7+i),0,-sin(elapsed*.7+i)),dt,1.,i%5==0)
	hud.text="M9 Rendering-Stresstest: 1000 Figuren + 200 Modelle · 128×128\n"+("Headless CPU, keine GPU-FPS" if DisplayServer.get_name()=="headless" else "FPS %d · Drawcalls %d"%[Engine.get_frames_per_second(),int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))])+"\nQ/E drehen · +/− zoomen · Esc beenden · kein Spielstand"
	return false

var times:Array[float]=[]
var last:=0
var frame:=0
func measure():
	if not is_instance_valid(hud):return
	var now:=Time.get_ticks_usec()
	frame+=1
	if frame>30:times.append((now-last)*.001)
	last=now
	if frame==30:
		root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../M9-Messungen/"+OS.get_environment("RUN")+".png"))
	if frame==151:
		times.remove_at(0)
		times.sort()
		print("120 frames median ms ",times[60]," p95 ",times[113]," draws ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," triangles ",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		quit()
