extends SceneTree
# Reusable trailer & store-page screenshot generator for Drei Reiche · Werkstatt.
# Usage:
#   xvfb-run -a -s "-screen 0 1920x1080x24" /workspace/godot-tools/Godot_v4.8-stable_linux.x86_64 \
#     --path /workspace/App-trailer/Drei-Reiche-Werkstatt --rendering-driver opengl3 \
#     --windowed --resolution 1920x1080 --script res://tools/trailer_shoot.gd \
#     -- --scene=alpine --res=1920x1080 --out=/workspace/trailer-shots
# Scenes: alpine | highland | river | coast | all

const AIController = preload("res://ai_controller.gd")
const Realms = preload("res://realms.gd")

var out_dir := "/workspace/trailer-shots"

func _initialize():
	call_deferred("run")

func set_canvas_children_vis(node: Node, vis: bool):
	if node is CanvasLayer:
		node.visible = vis
		for c in node.get_children():
			if c is CanvasItem:
				c.visible = vis
	for child in node.get_children():
		set_canvas_children_vis(child, vis)

func hide_all_hud(g: Node):
	if is_instance_valid(g.council):
		g.council.set_process(false)
	set_canvas_children_vis(root, false)

func show_gameplay_hud(g: Node):
	set_canvas_children_vis(root, true)
	if is_instance_valid(g.council):
		g.council.set_process(true)
		g.council.visible = true
	if is_instance_valid(g.menu_m7):
		g.menu_m7.visible = false
		for c in g.menu_m7.get_children():
			if c is CanvasItem:
				c.visible = false

func reveal_all_tiles(g: Node):
	for p in g.sim.tiles:
		g.sim.tiles[p].seen = true
	g.sim.terrain_epoch += 1
	g.rebuild(true)

func set_weather_fast(g: Node, hour: float, mode: int, render_frames: int = 3):
	g.weather.day_locked = true
	g.weather.hour = hour
	g.weather.set_mode(mode)
	for j in range(25):
		g.update_weather(0.4)
	for j in range(render_frames):
		g.update_weather(0.08)
		await process_frame

func create_cine_cam(g: Node) -> Camera3D:
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = 38.0
	cam.near = 0.2
	cam.far = 450.0
	g.add_child(cam)
	cam.current = true
	return cam

func find_building_of_type(g: Node, types: Array) -> Dictionary:
	for t in types:
		for b in g.sim.buildings.values():
			if b.done and b.type == t:
				return b
	return {}

func find_best_building_cluster(g: Node) -> Vector3:
	var sum := Vector3.ZERO
	var count := 0
	for b in g.sim.buildings.values():
		if b.done:
			sum += g.position_of(b.p)
			count += 1
	if count == 0:
		return g.position_of(g.sim.start)
	return sum / float(count)

func find_busy_carrier_pos(g: Node) -> Vector3:
	var best_pos: Vector3 = g.position_of(g.sim.start)
	var best_score: float = -1.0
	for c in g.carriers.get_children():
		if c is Node3D and c.visible:
			var p: Vector3 = c.global_position
			var d: float = p.distance_to(g.position_of(g.sim.start))
			if d > 1.8 and d < 12.0:
				var sc: float = 10.0 - abs(d - 5.0)
				if sc > best_score:
					best_score = sc
					best_pos = p
	return best_pos

func save_shot(filename: String):
	for j in range(3):
		await process_frame
	await RenderingServer.frame_post_draw
	var path := out_dir.path_join(filename)
	var img = root.get_texture().get_image()
	var err = img.save_png(path)
	print("SAVED ", path, " ", img.get_width(), "x", img.get_height(), " err=", err)

func build_thriving_city(g: Node, culture: String, seed_val: int, map_size: int, ticks: int, extra_types: Array = []):
	g.menu_m7.close_menu()
	g.reset_world(culture, seed_val, map_size)
	for k in ["wood", "boards", "stone", "clay", "brick", "grain", "iron", "coal", "bars", "tools", "water", "fish", "flour", "soldier"]:
		g.sim.stock[k] = max(int(g.sim.stock.get(k, 0)), 90)
	var planner = AIController.new()
	planner.ai = g.sim
	planner.difficulty = "hard"
	planner.config = JSON.parse_string(FileAccess.get_file_as_string("res://DATADAV/ai.json"))
	planner.settings = planner.config.difficulties.hard
	planner.prepare_starter(g.sim, g.sim.start)
	for t in extra_types:
		planner.try_build(t)
	for i in range(ticks):
		if i % 35 == 0:
			planner.plan()
		if i % 400 == 0:
			for t in extra_types:
				var has_t := false
				for b in g.sim.buildings.values():
					if b.type == t:
						has_t = true
						break
				if not has_t:
					planner.try_build(t)
		g.sim.tick(0.1)
	g.landscape.density = 2
	reveal_all_tiles(g)
	g.zoom = 14.0
	g.target_zoom = 14.0
	g.current_speed = 1.0
	g.update_camera()
	for j in range(6):
		await process_frame
	var types := {}
	for b in g.sim.buildings.values():
		if b.done:
			types[b.type] = int(types.get(b.type, 0)) + 1
	print("CITY ", culture, " total=", g.sim.buildings.size(), " roads=", g.sim.roads.size(), " carriers=", g.carriers.get_child_count(), " types=", types)

func run():
	var w := 1920
	var h := 1080
	var scene_name := "alpine"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--scene="):
			scene_name = arg.substr(8)
		elif arg.begins_with("--res="):
			var parts = arg.substr(6).split("x")
			if parts.size() == 2:
				w = int(parts[0])
				h = int(parts[1])
		elif arg.begins_with("--out="):
			out_dir = arg.substr(6)
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(w, h)

	var g = load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame

	if scene_name == "alpine" or scene_name == "all":
		await shoot_alpine(g)
	if scene_name == "highland" or scene_name == "all":
		await shoot_highland(g)
	if scene_name == "river" or scene_name == "all":
		await shoot_river(g)
	if scene_name == "coast" or scene_name == "all":
		await shoot_coast(g)

	quit()

func shoot_alpine(g: Node):
	await build_thriving_city(g, "alpine", 2026, 96, 12000, ["house", "wood", "sawmill", "farm", "mill", "bakery", "tower", "quarry", "brewery", "smith", "barracks"])
	var hq_pos: Vector3 = g.position_of(g.sim.start)
	var cluster: Vector3 = find_best_building_cluster(g)
	var cam := create_cine_cam(g)
	hide_all_hud(g)

	# 1. Golden-hour sweeping panorama
	await set_weather_fast(g, 16.9, 0, 4)
	cam.fov = 38.0
	cam.position = cluster + Vector3(15.5, 9.8, 17.5)
	cam.look_at(cluster + Vector3(0.0, 0.8, 0.0))
	await save_shot("01_Alpenbund_Abendsonne_Panorama.png")

	# 2. Low hero angle from village street toward HQ & bustling carriers
	var carrier_pos := find_busy_carrier_pos(g)
	var street_target := hq_pos.lerp(carrier_pos, 0.3)
	var dir_to_hq := (hq_pos - carrier_pos)
	dir_to_hq.y = 0.0
	if dir_to_hq.length() < 0.5:
		dir_to_hq = Vector3(-1, 0, -1)
	dir_to_hq = dir_to_hq.normalized()
	var cam_pos2 := carrier_pos - dir_to_hq * 4.5 + Vector3(0.0, 2.3, 0.0)
	cam_pos2.y = g.landscape.sample(cam_pos2.x, cam_pos2.z) + 2.3
	cam.fov = 40.0
	cam.position = cam_pos2
	cam.look_at(street_target + Vector3(0.0, 1.3, 0.0))
	await save_shot("02_Alpenbund_Dorfplatz_Nahaufnahme.png")

	# 3. Windmill & grain fields / bakery close-up
	var mill_b := find_building_of_type(g, ["mill", "farm", "bakery"])
	if not mill_b.is_empty():
		var mp: Vector3 = g.position_of(mill_b.p)
		await set_weather_fast(g, 16.4, 0, 3)
		cam.fov = 36.0
		var mcam := mp + Vector3(4.2, 2.6, 5.2)
		mcam.y = g.landscape.sample(mcam.x, mcam.z) + 2.6
		cam.position = mcam
		cam.look_at(mp + Vector3(0.0, 1.6, 0.0))
		await save_shot("09_Muehle_und_Backstube.png")

	# 4. Watchtower & soldiers specifically ("tower" is the watchtower building id)
	var wt_b := find_building_of_type(g, ["tower", "barracks", "fort"])
	if not wt_b.is_empty():
		var wp: Vector3 = g.position_of(wt_b.p)
		var wf: Vector3 = g.position_of(wt_b.flag)
		var wdir := (wf - wp)
		wdir.y = 0.0
		if wdir.length() < 0.1:
			wdir = Vector3(1, 0, 1)
		wdir = wdir.normalized()
		await set_weather_fast(g, 17.2, 0, 3)
		cam.fov = 36.0
		var wcam := wf + wdir * 4.2 + Vector3(-wdir.z, 0.0, wdir.x) * 2.4
		wcam.y = g.landscape.sample(wcam.x, wcam.z) + 2.5
		cam.position = wcam
		cam.look_at(wp + Vector3(0.0, 2.2, 0.0))
		await save_shot("07_Wachturm_und_Soldaten.png")

	# 5. Rain over the settlement
	await set_weather_fast(g, 14.2, 2, 10)
	cam.fov = 40.0
	cam.position = cluster + Vector3(-11.0, 6.8, 12.5)
	cam.look_at(cluster + Vector3(0.0, 0.9, 0.0))
	await save_shot("08_Regen_ueber_der_Werkstatt.png")

	# 6. Walk-mode (Dorfrundgang) using player_avatar's own third-person camera to avoid roof clipping
	await set_weather_fast(g, 16.0, 0, 3)
	cam.current = false
	g.camera.current = true
	g.toggle_walk_mode()
	g.player_avatar.cam_distance = 4.4
	g.player_avatar.cam_pitch = 0.36
	g.player_avatar.update_camera(1.0)
	hide_all_hud(g)
	await save_shot("03_Dorfrundgang_Spielerfigur.png")
	g.toggle_walk_mode()

	# 7. Authentic Gameplay HUD shot (orthographic overview with full HUD visible)
	cam.current = false
	g.camera.current = true
	g.camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	g.focus = Vector3(cluster.x, 0.0, cluster.z)
	g.zoom = 16.0
	g.target_zoom = 16.0
	g.yaw = deg_to_rad(38.0)
	g.update_camera()
	await set_weather_fast(g, 11.4, 0, 3)
	show_gameplay_hud(g)
	g.hud_m8.select_hq()
	g.hud_m8.update(0.5)
	await save_shot("10_Gameplay_Uebersicht_HUD.png")
	cam.queue_free()

func shoot_highland(g: Node):
	await build_thriving_city(g, "highland", 3037, 96, 12000, ["house", "wood", "quarry", "farm", "sheep", "weaver", "distillery", "iron", "tower", "smith"])
	var cluster: Vector3 = find_best_building_cluster(g)
	var cam := create_cine_cam(g)
	hide_all_hud(g)

	# Morning mist / cool golden dawn over Highland clans
	await set_weather_fast(g, 7.3, 1, 4)
	cam.fov = 38.0
	cam.position = cluster + Vector3(14.5, 9.0, 15.5)
	cam.look_at(cluster + Vector3(0.0, 1.0, 0.0))
	await save_shot("04_Hochlandclans_Morgennebel.png")

	# Highland village / mine & quarry close-up
	var mine_b := find_building_of_type(g, ["iron", "coal", "graniteMine", "quarry", "distillery"])
	if not mine_b.is_empty():
		var mp: Vector3 = g.position_of(mine_b.p)
		await set_weather_fast(g, 9.8, 0, 3)
		cam.fov = 38.0
		var mcam := mp + Vector3(5.2, 3.0, 5.6)
		mcam.y = g.landscape.sample(mcam.x, mcam.z) + 2.6
		cam.position = mcam
		cam.look_at(mp + Vector3(0.0, 1.1, 0.0))
		await save_shot("11_Hochlandclans_Nahaufnahme.png")
	cam.queue_free()

func shoot_river(g: Node):
	await build_thriving_city(g, "river", 4049, 96, 12000, ["house", "wood", "clay", "brickworks", "farm", "irrigation", "dairy", "cheese", "tower", "mill"])
	var cluster: Vector3 = find_best_building_cluster(g)
	var cam := create_cine_cam(g)
	hide_all_hud(g)

	# Bright warm sunlit Flussreich overview
	await set_weather_fast(g, 15.4, 0, 4)
	cam.fov = 38.0
	cam.position = cluster + Vector3(-14.5, 9.0, 15.5)
	cam.look_at(cluster + Vector3(0.0, 0.9, 0.0))
	await save_shot("05_Flussreich_Sonnige_Metropole.png")
	cam.queue_free()

func shoot_coast(g: Node):
	g.menu_m7.close_menu()
	g.reset_world("alpine", 707, 72)
	var s = g.sim
	var a = AIController.new()
	a.ai = s
	a.difficulty = "hard"
	a.config = JSON.parse_string(FileAccess.get_file_as_string("res://DATADAV/ai.json"))
	a.settings = a.config.difficulties.hard
	for p in s.tiles:
		var q: Vector2i = p - s.start
		if abs(q.x) < 22 and abs(q.y) < 18:
			if q.y <= -4:
				s.tiles[p].water = true
				s.tiles[p].height = 0.0
				s.tiles[p].trees = 0
				s.tiles[p].rock = false
			elif q.y == -3:
				s.tiles[p].water = false
				s.tiles[p].height = 0.15
				s.tiles[p].trees = 0
				s.tiles[p].rock = false
	for k in ["wood", "boards", "stone", "clay", "brick", "grain", "iron", "coal", "bars", "tools"]:
		s.stock[k] = 120
	for k in ["house", "storage", "port", "shipyard", "wood", "sawmill", "farm", "tower", "shrine", "house"]:
		a.try_build(k)
		for j in range(900):
			s.tick(0.1)
	Realms.command(s, "ship")
	for j in range(2500):
		s.tick(0.1)
	Realms.command(s, "explore")
	for j in range(1000):
		s.tick(0.1)
	Realms.command(s, "freight")
	for j in range(300):
		s.tick(0.1)
	g.landscape.density = 2
	reveal_all_tiles(g)
	g.zoom = 14.0
	g.target_zoom = 14.0
	g.current_speed = 1.0
	g.update_camera()
	for j in range(6):
		await process_frame
	print("COAST ships=", Realms.state(s).ships, " buildings=", s.buildings.size(), " roads=", s.roads.size())
	var port_b := find_building_of_type(g, ["port", "shipyard"])
	var target: Vector3 = g.position_of(port_b.p) if not port_b.is_empty() else g.position_of(s.start)
	var cam := create_cine_cam(g)
	hide_all_hud(g)
	await set_weather_fast(g, 16.6, 0, 4)
	cam.fov = 40.0
	cam.position = target + Vector3(11.0, 6.2, -13.0)
	cam.look_at(target + Vector3(0.0, 0.8, 2.0))
	await save_shot("06_Kueste_Hafen_und_Schiffe.png")
	cam.queue_free()
