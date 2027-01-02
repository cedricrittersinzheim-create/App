extends SceneTree
# Reusable trailer & store-page screenshot generator for Drei Reiche · Werkstatt.
# Usage:
#   xvfb-run -a -s "-screen 0 1920x1080x24" godot --path <project> --rendering-driver opengl3 \
#     --windowed --resolution 1920x1080 --script res://tools/trailer_shoot.gd \
#     -- --scene=all --res=1920x1080 --out=/workspace/trailer-shots/final
# Scenes: alpine | highland | river | coast | all
# Optional: --shots=01,03,09 captures only the listed numbered shots.

const AIController = preload("res://ai_controller.gd")
const Realms = preload("res://realms.gd")
const Hex = preload("res://hex_grid.gd")

var out_dir := "/workspace/trailer-shots/final"
var only_shots: Array = []
var game: Node
var hud_saved := {}
var hud_hidden := false
var fill_light: DirectionalLight3D
var last_target := Vector3.ZERO
# Selected panorama views for the default seeds: [azimuth, elevation, distance].
const CAMERA_PRESETS := {
	"01": [270.0, 25.0, 18.5],
	"04": [0.0, 23.0, 15.0],
	"08": [90.0, 27.0, 17.0],
	"02": [270.0, 30.0, 13.0],
	"05": [135.0, 24.0, 15.0],
	"11": [15.0, 26.0, 7.0],
}

func _initialize():
	call_deferred("run")

func wanted(n: String) -> bool:
	return only_shots.is_empty() or n in only_shots

func hide_all_hud(g: Node):
	if not hud_hidden:
		hud_saved.clear()
		remember_hud(root)
	hud_hidden = true
	if is_instance_valid(g.council):
		g.council.set_process(false)
	apply_hide(root)

func remember_hud(node: Node):
	if node is CanvasLayer:
		for c in node.get_children():
			if c is CanvasItem:
				hud_saved[c.get_instance_id()] = c.visible
	for child in node.get_children():
		remember_hud(child)

func apply_hide(node: Node):
	if node is CanvasLayer:
		for c in node.get_children():
			if c is CanvasItem:
				c.hide()
	elif node is Label3D:
		node.hide()
	for child in node.get_children():
		apply_hide(child)

func show_gameplay_hud(g: Node):
	for id in hud_saved:
		var obj = instance_from_id(id)
		if is_instance_valid(obj):
			obj.visible = hud_saved[id]
	hud_hidden = false
	if is_instance_valid(g.council):
		g.council.set_process(true)
		g.council.visible = true
	if is_instance_valid(g.base_ui_layer):
		g.base_ui_layer.visible = true

func reveal_all_tiles(g: Node):
	for p in g.sim.tiles:
		g.sim.tiles[p].seen = true
	g.sim.terrain_epoch += 1
	g.rebuild(true)

func set_weather_fast(g: Node, hour: float, mode: int, render_frames: int = 3):
	g.current_speed = 1.0
	g.weather.day_locked = true
	g.weather.hour = hour
	g.weather.set_mode(mode)
	for j in range(40):
		g.update_weather(0.4)
	for j in range(render_frames):
		g.update_weather(0.08)
		await process_frame

func create_cine_cam(g: Node) -> Camera3D:
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = 38.0
	cam.near = 0.1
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

func model_of(g: Node, b: Dictionary) -> Node3D:
	if b.is_empty() or not g.structure_cache.has(b.id):
		return null
	for n in g.structure_cache[b.id].nodes:
		if is_instance_valid(n):
			if n.has_meta("building_type"):
				return n
			for child in n.find_children("*", "Node3D", true, false):
				if child.has_meta("building_type"):
					return child
	return null

func bounds_of(model: Node3D) -> AABB:
	var found := false
	var result := AABB()
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var box_now: AABB = mi.global_transform * mi.mesh.get_aabb()
		result = result.merge(box_now) if found else box_now
		found = true
	if model is MeshInstance3D and model.mesh != null:
		var own: AABB = model.global_transform * model.mesh.get_aabb()
		result = result.merge(own) if found else own
		found = true
	if not found:
		return AABB(model.global_position, Vector3.ONE)
	return result

func center_of(g: Node, b: Dictionary) -> Vector3:
	var m := model_of(g, b)
	if m != null:
		var bb := bounds_of(m)
		return Vector3(bb.get_center().x, bb.position.y, bb.get_center().z)
	var p := Vector3.ZERO
	var cells: Array = g.sim.building_cells(b)
	for q in cells:
		p += g.position_of(q)
	return p / float(cells.size())

func find_best_building_cluster(g: Node) -> Vector3:
	# Dense settlement core: choose the building with the most neighbours.
	var points: Array[Vector3] = []
	for b in g.sim.buildings.values():
		if b.done:
			points.append(center_of(g, b))
	if points.is_empty():
		return g.position_of(g.sim.start)
	var best := points[0]
	var best_score := -1.0
	for p in points:
		var score := 0.0
		for q in points:
			score += maxf(0.0, 1.0 - p.distance_to(q) / 8.0)
		if score > best_score:
			best_score = score
			best = p
	var sum := Vector3.ZERO
	var count := 0
	for p in points:
		if p.distance_to(best) < 6.5:
			sum += p
			count += 1
	return sum / float(maxi(count, 1))

func flat(v: Vector3) -> Vector3:
	v.y = 0.0
	return v.normalized() if v.length() > 0.001 else Vector3(0, 0, 1)

func frame_camera(g: Node, cam: Camera3D, target: Vector3, distance: float, elevation: float, preferred: Vector3 = Vector3.ZERO, subject_id: int = -1, spread: float = 0.7) -> Vector3:
	var obstacles: Array = []
	for b in g.sim.buildings.values():
		if not b.done and not g.structure_cache.has(b.id):
			continue
		var m := model_of(g, b)
		if m != null:
			var bb := bounds_of(m)
			if bb.get_center().distance_to(target) < distance + 12.0:
				obstacles.append({"id": int(b.id), "box": bb.grow(-0.08)})
	var trees: Array = []
	for t in g.landscape.tree_data:
		var tp := Vector3(t[0], t[1], t[2])
		if Vector2(tp.x - target.x, tp.z - target.z).length() < distance + 8.0:
			var s: float = t[3]
			trees.append(AABB(tp + Vector3(-.42 * s, .05, -.42 * s), Vector3(.84 * s, 1.75 * s, .84 * s)))
	# Freeze the simulation so characters remain where the camera evaluation found them.
	g.current_speed = 0.0
	var flag_points: Array[Vector3] = []
	for flag_node in g.flags_visual:
		if is_instance_valid(flag_node) and flag_node.is_visible_in_tree():
			if flag_node.global_position.distance_to(target) < distance + 3.0:
				flag_points.append(flag_node.global_position)
	var carriers_near: Array[Vector3] = []
	for person in g.carriers.get_children():
		if person is Node3D and person.visible:
			carriers_near.append(person.global_position)

	var sun_dir := flat(g.weather.sun.transform.basis.z)
	var best_pos := target + Vector3(0, distance * .6, distance * .8)
	var best_dir := Vector3.BACK
	var best_score := -INF
	for level in range(2):
		var elev := deg_to_rad(elevation + level * 6.0)
		for i in range(24):
			var angle := TAU * float(i) / 24.0
			var dir := Vector3(sin(angle), 0, cos(angle))
			var pos := target + dir * distance * cos(elev) + Vector3.UP * distance * sin(elev)
			var ground: float = g.landscape.sample(pos.x, pos.z)
			if pos.y < ground + .65:
				pos.y = ground + .65
			var score := 0.0
			score += dir.dot(sun_dir) * 2.2
			if preferred.length() > .01:
				score += dir.dot(flat(preferred)) * 3.0
			score -= level * 3.5
			var side := Vector3(dir.z, 0, -dir.x)
			var samples: Array[Vector3] = [target, target + side * spread, target - side * spread, target + Vector3.UP * spread * .6, target - Vector3.UP * spread * .55]
			for ob in obstacles:
				var bb: AABB = ob.box
				if bb.grow(.35).has_point(pos):
					score -= 80.0
				if int(ob.id) == subject_id:
					continue
				# Cheap rejection: distance from obstacle to the camera/target segment.
				var ctr := bb.get_center()
				var ray := pos - target
				var along := clampf((ctr - target).dot(ray) / ray.length_squared(), 0.0, 1.0)
				if ctr.distance_to(target + ray * along) > bb.size.length() * .5 + spread + 1.0:
					continue
				for sp in samples:
					if bb.intersects_segment(pos, sp) != null:
						score -= 5.0
			for tb in trees:
				var tbx: AABB = tb
				var ctr := tbx.get_center()
				var ray := pos - target
				var along := clampf((ctr - target).dot(ray) / ray.length_squared(), 0.0, 1.0)
				var dist_tree := ctr.distance_to(target + ray * along)
				if pos.distance_to(ctr) < 1.5:
					score -= 25.0
				if dist_tree > tbx.size.length() * .5 + spread + .3:
					continue
				for sp in samples:
					if tbx.intersects_segment(pos, sp) != null:
						score -= 2.4 * (1.0 + along)
			for j in range(1, 13):
				var t0 := float(j) / 13.0
				for lateral in [-.65, 0.0, .65]:
					var sp: Vector3 = (target + side * spread * float(lateral)).lerp(pos, t0)
					if g.landscape.sample(sp.x, sp.z) > sp.y - .05:
						score -= 4.5
			var forward := (target - pos).normalized()
			var right := forward.cross(Vector3.UP).normalized()
			var up := right.cross(forward).normalized()
			var tan_y := tan(deg_to_rad(cam.fov * .5))
			var tan_x := tan_y * 16.0 / 9.0
			var cam_dist := pos.distance_to(target)
			# Penalize objects that loom between the lens and the settlement.
			for ob in obstacles:
				if int(ob.id) == subject_id:
					continue
				var bb: AABB = ob.box
				var v := bb.get_center() - pos
				var z := v.dot(forward)
				if z <= .05 or z > cam_dist - 1.6:
					continue
				var x := v.dot(right) / (z * tan_x)
				var y := v.dot(up) / (z * tan_y)
				var radius := maxf(bb.size.y, maxf(bb.size.x, bb.size.z)) / (z * tan_y * 2.0)
				if absf(x) < 1.0 + radius and absf(y) < 1.0 + radius and radius > .22:
					score -= minf(22.0, pow(radius - .22, 1.3) * 30.0)
			for cp in carriers_near:
				var dc := cp.distance_to(pos)
				var v: Vector3 = cp + Vector3.UP * .4 - pos
				var z := v.dot(forward)
				var near_limit := minf(3.0, distance * .52)
				if dc < near_limit:
					score -= 35.0
				elif z > .05 and z < cam_dist * .72:
					var x := v.dot(right) / (z * tan_x)
					var y := v.dot(up) / (z * tan_y)
					if absf(x) < 1.1 and absf(y) < 1.15:
						score -= 12.0 * (1.0 - z / (cam_dist * .72)) + 2.0
			for fp in flag_points:
				var v := fp - pos
				var z := v.dot(forward)
				if z > .05 and z < cam_dist * .75:
					var x := v.dot(right) / (z * tan_x)
					var y := v.dot(up) / (z * tan_y)
					if absf(x) < 1.1 and absf(y) < 1.15:
						score -= 3.0 + 10.0 * (1.0 - z / (cam_dist * .75))
			for tb in trees:
				var tbx: AABB = tb
				var v := tbx.get_center() - pos
				var z := v.dot(forward)
				if z > .05 and z < cam_dist * .6:
					var x := v.dot(right) / (z * tan_x)
					var y := v.dot(up) / (z * tan_y)
					if absf(x) < 1.1 and absf(y) < 1.2:
						score -= minf(12.0, tbx.size.y / (z * tan_y) * 5.0)
			var cell := Hex.cell(Vector2(pos.x, pos.z))
			if not g.sim.tiles.has(cell):
				score -= 15.0
			if score > best_score:
				best_score = score
				best_pos = pos
				best_dir = dir
	last_target = target
	cam.position = best_pos
	cam.look_at(target)
	cam.current = true
	g.focus = Vector3(target.x, target.y, target.z)
	print("CAMERA target=", target, " pos=", best_pos, " score=", snapped(best_score, .01))
	return best_dir

func frame_building(g: Node, cam: Camera3D, b: Dictionary, distance: float, elevation: float, include_flag: bool = false):
	var m := model_of(g, b)
	var base := center_of(g, b)
	var bb := AABB(base - Vector3(1, 0, 1), Vector3(2, 2, 2))
	if m != null:
		bb = bounds_of(m)
	var target := base + Vector3.UP * bb.size.y * .46
	var flag: Vector3 = g.position_of(b.flag)
	var front := flat(flag - base)
	if include_flag:
		target = target.lerp(flag + Vector3.UP * .65, .30)
	var size := maxf(bb.size.y, maxf(bb.size.x, bb.size.z))
	var dist := maxf(distance, size * 2.35)
	cam.fov = 40.0
	print("BUILDING ", b.type, " bounds=", bb, " garrison=", b.get("garrison", []))
	return frame_camera(g, cam, target, dist, elevation, front.rotated(Vector3.UP, .4), int(b.id), clampf(size * .3, .35, 1.1))

func apply_photo_lighting():
	if game == null:
		return
	var active_cam: Camera3D = root.get_viewport().get_camera_3d()
	var env: Environment = game.weather.environment
	env.tonemap_exposure = 1.25 if game.weather.mode == 0 else 1.38
	if not is_instance_valid(fill_light):
		fill_light = DirectionalLight3D.new()
		fill_light.light_color = Color("#fff4e4")
		fill_light.shadow_enabled = false
		fill_light.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
		root.add_child(fill_light)
	if active_cam != null:
		var toward_cam := active_cam.global_basis.z
		var direction := (toward_cam + Vector3.UP * .8 + active_cam.global_basis.x * .25).normalized()
		fill_light.global_position = active_cam.global_position
		fill_light.look_at(fill_light.global_position - direction, Vector3.UP)
		fill_light.light_energy = .24 if game.weather.mode == 0 else .34

func save_shot(filename: String):
	if game != null and game.weather.mode == 2:
		var droplet = game.weather.particles.mesh as BoxMesh
		if droplet != null:
			droplet.size = Vector3(.006, .28, .006)
	var key := filename.substr(0, 2)
	if CAMERA_PRESETS.has(key) and hud_hidden:
		var preset: Array = CAMERA_PRESETS[key]
		var cam: Camera3D = root.get_viewport().get_camera_3d()
		var angle := deg_to_rad(float(preset[0]))
		var elev := deg_to_rad(float(preset[1]))
		var dist := float(preset[2])
		var dir := Vector3(sin(angle), 0, cos(angle))
		cam.global_position = last_target + dir * dist * cos(elev) + Vector3.UP * dist * sin(elev)
		var ground: float = game.landscape.sample(cam.global_position.x, cam.global_position.z)
		cam.global_position.y = maxf(cam.global_position.y, ground + .8)
		cam.look_at(last_target)
	apply_photo_lighting()
	for j in range(2):
		apply_photo_lighting()
		if hud_hidden:
			apply_hide(root)
		await process_frame
	if hud_hidden:
		apply_hide(root)
	var active_cam: Camera3D = root.get_viewport().get_camera_3d()
	if active_cam != null and game != null:
		game.weather.sun.directional_shadow_max_distance = maxf(60.0, active_cam.global_position.distance_to(game.focus) + 35.0)
	await process_frame
	await RenderingServer.frame_post_draw
	var path := out_dir.path_join(filename)
	var img = root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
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
		elif arg.begins_with("--shots="):
			only_shots = Array(arg.substr(8).split(","))
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_size = Vector2i(1600, 900)
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	root.size = Vector2i(w, h)

	var g = load("res://main.tscn").instantiate()
	game = g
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

func military_building(g: Node) -> Dictionary:
	var best := {}
	var best_score := -1
	for b in g.sim.buildings.values():
		if b.done and g.sim.military.garrisons.has(b.type):
			var n: int = b.get("garrison", []).size() if b.get("occupied", false) else 0
			var score: int = n * 10 + (3 if b.type == "tower" else 0)
			if score > best_score:
				best_score = score
				best = b
	if best.is_empty():
		best = find_building_of_type(g, ["barracks", "tower", "hq"])
	return best

func overview(g: Node, cam: Camera3D, cluster: Vector3, distance: float, elevation: float, preferred: Vector3 = Vector3.ZERO):
	cam.fov = 38.0
	frame_camera(g, cam, cluster + Vector3.UP * .5, distance, elevation, preferred, -1, 2.2)

func shoot_alpine(g: Node):
	await build_thriving_city(g, "alpine", 2026, 96, 12000, ["house", "wood", "sawmill", "farm", "mill", "bakery", "tower", "quarry", "brewery", "smith", "barracks"])
	var cluster: Vector3 = find_best_building_cluster(g)
	var hq := find_building_of_type(g, ["hq"])
	var cam := create_cine_cam(g)
	hide_all_hud(g)

	if wanted("01"):
		await set_weather_fast(g, 16.1, 0, 4)
		overview(g, cam, cluster, 19.0, 32.0)
		await save_shot("01_Alpenbund_Abendsonne_Panorama.png")

	if wanted("02"):
		await set_weather_fast(g, 14.8, 0, 3)
		# Medium shot of the central lanes, houses and carriers.
		cam.fov = 40.0
		var look := cluster + Vector3(-.35, .45, .65)
		frame_camera(g, cam, look, 10.0, 28.0, Vector3(-1, 0, 0), -1, 1.3)
		await save_shot("02_Alpenbund_Dorfplatz_Nahaufnahme.png")

	if wanted("09"):
		await set_weather_fast(g, 15.8, 0, 3)
		var mill_b := find_building_of_type(g, ["mill", "farm", "bakery"])
		if not mill_b.is_empty():
			var mill_center := center_of(g, mill_b)
			var bakery := find_building_of_type(g, ["bakery"])
			var look := mill_center + Vector3.UP * .55
			if not bakery.is_empty():
				var bakery_center := center_of(g, bakery)
				if mill_center.distance_to(bakery_center) < 5.0:
					look = mill_center.lerp(bakery_center, .35) + Vector3.UP * .55
			cam.fov = 40.0
			frame_camera(g, cam, look, 5.8, 32.0, Vector3(-1, 0, .3), int(mill_b.id), .85)
			await save_shot("09_Muehle_und_Backstube.png")

	if wanted("07"):
		await set_weather_fast(g, 15.9, 0, 3)
		var wt := find_building_of_type(g, ["tower", "fortress", "barracks"])
		if wt.is_empty() or wt.get("garrison", []).is_empty():
			wt = military_building(g)
		if not wt.is_empty():
			frame_building(g, cam, wt, 7.5, 48.0, false)
			await save_shot("07_Wachturm_und_Soldaten.png")

	if wanted("08"):
		await set_weather_fast(g, 14.2, 2, 12)
		overview(g, cam, cluster, 14.5, 32.0, -flat(g.weather.sun.transform.basis.z).rotated(Vector3.UP, 1.2))
		await save_shot("08_Regen_ueber_der_Werkstatt.png")

	if wanted("03"):
		await set_weather_fast(g, 15.5, 0, 3)
		g.current_speed = 0.0
		cam.current = false
		g.camera.current = true
		g.toggle_walk_mode()
		g.current_speed = 0.0
		var av = g.player_avatar
		var boxes: Array[AABB] = []
		for b in g.sim.buildings.values():
			var m := model_of(g, b)
			if m != null:
				boxes.append(bounds_of(m))
		# Stand on the outer edge of the village and look back toward its centre.
		var best_cell: Vector2i = av.current_cell()
		var best_score := -INF
		var center_cell := Hex.cell(Vector2(cluster.x, cluster.z))
		var sun_dir := flat(g.weather.sun.transform.basis.z)
		for p in Hex.range_cells(center_cell, 7):
			if not g.sim.tiles.has(p):
				continue
			var pos: Vector3 = av.cell_world(p)
			if not av.can_stand_at(pos):
				continue
			var t: Dictionary = g.sim.tiles[p]
			var d := Vector2(pos.x - cluster.x, pos.z - cluster.z).length()
			var outward := flat(pos - cluster)
			var score := -absf(d - 3.4) * 1.5 + outward.dot(sun_dir) * 1.5
			if t.trees > 0:
				score -= 8.0
			if g.sim.flags.has(p):
				score -= 3.0
			var camera_pos := pos + outward * 3.4 + Vector3.UP * 2.9
			var head := pos + Vector3.UP * .65
			var behind := pos - outward * 3.0 + Vector3.UP * .8
			for box_now in boxes:
				if box_now.grow(.15).has_point(head):
					score -= 30.0
				if box_now.grow(.15).intersects_segment(camera_pos, head) != null:
					score -= 20.0
			# Prefer a background with several recognizable village buildings.
			var background := 0
			for box_now in boxes:
				var rel := box_now.get_center() - pos
				rel.y = 0.0
				if rel.length() < 4.5 and rel.length() > .8 and rel.normalized().dot(-outward) > .45:
					background += 1
			score += minf(float(background), 5.0) * 1.1
			for j in range(1, 9):
				var sp := head.lerp(camera_pos, float(j) / 8.0)
				if g.landscape.sample(sp.x, sp.z) > sp.y - .1:
					score -= 8.0
				var road_sp := head.lerp(behind, float(j) / 8.0)
				if g.landscape.sample(road_sp.x, road_sp.z) > road_sp.y + .5:
					score -= 2.0
			for tree in g.landscape.tree_data:
				var tp := Vector3(tree[0], tree[1], tree[2])
				if tp.distance_to(pos) < 6.0:
					var ts: float = tree[3]
					var tb := AABB(tp + Vector3(-.45 * ts, 0, -.45 * ts), Vector3(.9 * ts, 1.8 * ts, .9 * ts))
					if tb.intersects_segment(camera_pos, head - outward * 1.5) != null:
						score -= 10.0
			# Avoid a foreground ridge and keep nearby carriers away from the lens.
			var lateral := Vector3(outward.z, 0, -outward.x)
			for j in range(1, 5):
				for side_sign in [-1.0, 0.0, 1.0]:
					var fp: Vector3 = pos + outward * float(j) * .65 + lateral * side_sign * float(j) * .45
					var rise: float = g.landscape.sample(fp.x, fp.z) - pos.y
					if rise > .15:
						score -= (rise - .15) * 8.0
			for person in g.carriers.get_children():
				if person is Node3D and person.visible:
					var rel: Vector3 = person.global_position - pos
					if rel.length() < 1.2:
						score -= 6.0
					elif rel.length() < 4.5 and rel.dot(outward) > 0.0:
						score -= 8.0
					elif camera_pos.distance_to(person.global_position) < 2.5:
						score -= 15.0
			if score > best_score:
				best_score = score
				best_cell = p
		av.world_pos = av.cell_world(best_cell)
		var face := flat(cluster - av.world_pos)
		av.facing_dir = face
		if is_instance_valid(av.actor):
			av.actor.position = av.world_pos
			av.actor.rotation.y = atan2(face.x, face.z)
			av.update_visual_pose(0.0, 0.0)
		cam.fov = 45.0
		cam.global_position = av.world_pos - face * 3.4 + Vector3.UP * 2.9
		cam.global_position.y = maxf(cam.global_position.y, g.landscape.sample(cam.global_position.x, cam.global_position.z) + .8)
		var target: Vector3 = av.world_pos + Vector3.UP * .45 + face * .45
		cam.look_at(target)
		cam.current = true
		last_target = target
		g.focus = target
		print("AVATAR ", av.world_pos, " direction ", face)
		hide_all_hud(g)
		await save_shot("03_Dorfrundgang_Spielerfigur.png")
		g.toggle_walk_mode()

	if wanted("10"):
		cam.current = false
		g.camera.current = true
		g.camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		g.focus = Vector3(cluster.x, 0.0, cluster.z)
		g.zoom = 13.5
		g.target_zoom = 13.5
		g.yaw = deg_to_rad(38.0)
		g.update_camera()
		await set_weather_fast(g, 11.4, 0, 3)
		g.current_speed = 0.0
		show_gameplay_hud(g)
		g.hud_m8.close_popups()
		g.hud_m8.select_hq()
		g.current_speed = 1.0
		g.hud_m8.update(0.5)
		await save_shot("10_Gameplay_Uebersicht_HUD.png")
	cam.queue_free()
	g.camera.current = true

func shoot_highland(g: Node):
	await build_thriving_city(g, "highland", 3037, 96, 12000, ["house", "wood", "quarry", "farm", "sheep", "weaver", "distillery", "iron", "tower", "smith"])
	var cluster: Vector3 = find_best_building_cluster(g)
	var cam := create_cine_cam(g)
	hide_all_hud(g)
	if wanted("04"):
		await set_weather_fast(g, 8.5, 1, 4)
		overview(g, cam, cluster, 17.5, 31.0)
		await save_shot("04_Hochlandclans_Morgennebel.png")
	if wanted("11"):
		await set_weather_fast(g, 10.0, 0, 3)
		var b := find_building_of_type(g, ["hq", "distillery", "shrine", "iron"])
		if not b.is_empty():
			frame_building(g, cam, b, 7.0, 26.0, false)
			await save_shot("11_Hochlandclans_Nahaufnahme.png")
	cam.queue_free()
	g.camera.current = true

func shoot_river(g: Node):
	await build_thriving_city(g, "river", 4049, 96, 12000, ["house", "wood", "clay", "brickworks", "farm", "irrigation", "dairy", "cheese", "tower", "mill"])
	var cluster: Vector3 = find_best_building_cluster(g)
	var cam := create_cine_cam(g)
	hide_all_hud(g)
	if wanted("05"):
		await set_weather_fast(g, 11.0, 0, 4)
		overview(g, cam, cluster, 15.0, 31.0)
		await save_shot("05_Flussreich_Sonnige_Metropole.png")
	cam.queue_free()
	g.camera.current = true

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
	var target: Vector3 = center_of(g, port_b) if not port_b.is_empty() else g.position_of(s.start)
	var cam := create_cine_cam(g)
	hide_all_hud(g)
	# Morning light avoids the harsh specular glare of the afternoon sea.
	await set_weather_fast(g, 11.0, 0, 4)

	# Frame the actual ferry supplied by the simulation together with the harbour.
	var ferry: Node3D = null
	for person in g.carriers.get_children():
		if person.has_meta("vessel") and is_instance_valid(person.get_meta("vessel")):
			ferry = person.get_meta("vessel")
			break
	for i in range(120):
		if ferry != null and ferry.global_position.distance_to(target) < 5.5:
			var fc := Hex.cell(Vector2(ferry.global_position.x, ferry.global_position.z))
			if s.tiles.has(fc) and s.tiles[fc].water:
				break
		for k in range(5):
			s.tick(.1)
		await process_frame
		for person in g.carriers.get_children():
			if person.has_meta("vessel") and is_instance_valid(person.get_meta("vessel")):
				ferry = person.get_meta("vessel")
				break
	var look := target + Vector3.UP * .6
	if ferry != null:
		print("FERRY ", ferry.global_position, " port ", target)
		var fd := ferry.global_position.distance_to(target)
		look = target.lerp(ferry.global_position, .45 if fd < 10.0 else .2) + Vector3.UP * .5
	var sea := flat(g.position_of(s.start + Vector2i(0, -1)) - g.position_of(s.start))
	cam.fov = 40.0
	var dist := 11.5
	if ferry != null:
		dist = maxf(dist, ferry.global_position.distance_to(target) * 1.3)
	look = target + Vector3.UP * .45
	frame_camera(g, cam, look, minf(dist, 18.0), 27.0, sea.rotated(Vector3.UP, .65), -1, 1.2)
	# Diagonal view along the shoreline keeps both the harbour and the ferry clear.
	var coast_dir: Vector3 = sea.rotated(Vector3.UP, -1.25)
	var coast_elev := deg_to_rad(35.0)
	cam.global_position = look + coast_dir * 10.5 * cos(coast_elev) + Vector3.UP * 10.5 * sin(coast_elev)
	cam.global_position.y = maxf(cam.global_position.y, g.landscape.sample(cam.global_position.x, cam.global_position.z) + 1.0)
	cam.look_at(look)
	g.focus = look
	await save_shot("06_Kueste_Hafen_und_Schiffe.png")
	cam.queue_free()
	g.camera.current = true
