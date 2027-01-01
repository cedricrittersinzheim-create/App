extends SceneTree
const Hex=preload("res://hex_grid.gd")
var g
var started:=0
var last:=0
var times:Array[float]=[]
var minute:=0
var duration:=600
var peak_memory:=0.
var peak_draws:=0.
func _initialize():call_deferred("start")
func start():
	if OS.has_environment("SECONDS_M12"):duration=int(OS.get_environment("SECONDS_M12"))
	g=load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	var menu=g.menu_m7
	for size in [0,2,1]:
		menu.open_menu()
		menu.mode_buttons.solo.pressed.emit()
		menu.culture_choice.select(0)
		menu.size_choice.select(size)
		menu.seed_choice.value=707
		var begin:=Time.get_ticks_msec()
		menu.start_button.pressed.emit()
		print("Map ",g.sim.size," menu to reset complete ms ",Time.get_ticks_msec()-begin)
	var s=g.sim
	for kind in ["sawmill","wood","forester","quarry","farm"]:
		for p in Hex.range_cells(s.start,7):
			if s.placement(kind,p,0)!="":continue
			g.selection=kind
			g.rotation_index=0
			g.click(p)
			var b=s.buildings[s.occupied[p]]
			g.selection="road"
			for flag in s.flags:
				if flag==b.flag:continue
				g.road_path.clear()
				g.click(flag)
				if not g.road_preview_to(b.flag).is_empty():
					g.click(b.flag)
					break
			g.road_path.clear()
			break
	g.selection=""
	print("Buildings ",s.buildings.size()," roads ",s.roads.size()," zoom ",g.zoom," speed ",g.current_speed)
	await create_timer(2.).timeout
	started=Time.get_ticks_usec()
	last=started
func _process(_dt):
	if started==0:return false
	var now:=Time.get_ticks_usec()
	var seconds:float=(now-started)*.000001
	times.append((now-last)*.001)
	last=now
	peak_memory=maxf(peak_memory,Performance.get_monitor(Performance.MEMORY_STATIC))
	peak_draws=maxf(peak_draws,Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	if seconds>=60*(minute+1) or seconds>=duration:
		minute+=1
		var sorted:=times.duplicate()
		sorted.sort()
		print("Elapsed ",seconds," FPS ",times.size()/seconds," p95 ms ",sorted[floori(.95*sorted.size())]," max ms ",sorted.back()," peak Godot static MiB ",peak_memory/1048576.," peak draws ",peak_draws," ticks ",g.sim.simulation_ticks," receipts ",g.sim.receipts.size())
		if seconds>=duration:
			if DisplayServer.get_name()!="headless":root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../M12-Bilder/spiel.png"))
			return true
	return false
