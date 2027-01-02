extends Node3D
const Hex = preload("res://hex_grid.gd")
const Worker = preload("res://worker.gd")

const WALK_SPEED := 1.45
const RUN_SPEED := 2.85
const INTERACT_RANGE := 1.85
const BUILD_RANGE := 2.25
const INTERACT_COOLDOWN := 0.55
const MAX_STEP_HEIGHT := 1.8

const RESOURCE_NAMES := {
	"wood": "Holz", "boards": "Bretter", "stone": "Stein", "clay": "Lehm", "brick": "Ziegel",
	"grain": "Korn", "flour": "Mehl", "fish": "Fisch", "water": "Wasser", "iron": "Eisen",
	"coal": "Kohle", "bars": "Barren", "tools": "Werkzeug", "hammer": "Hammer", "pretzel": "Brezeln",
	"bread": "Brot", "beer": "Bier", "milk": "Milch", "cheese": "Käse", "meat": "Fleisch",
	"hide": "Felle", "wool": "Wolle", "gold": "Gold", "coins": "Münzen", "salt": "Salz",
	"gemstone": "Edelstein", "weapons": "Waffen", "shield": "Schilde", "ox": "Ochsen",
	"kilt": "Kilt", "whisky": "Whisky", "preserved": "Pökelfisch", "leather": "Leder"
}
const RESOURCE_COLORS := {
	"wood": Color("#755333"), "boards": Color("#c79b61"), "stone": Color("#a7aaa4"),
	"clay": Color("#b97949"), "brick": Color("#aa5035"), "grain": Color("#dcbc51"),
	"flour": Color("#e6d3ac"), "fish": Color("#6bacc0"), "iron": Color("#b0a9a0"),
	"coal": Color("#393c42"), "bars": Color("#aeb6ba"), "water": Color("#599db9"),
	"pretzel": Color("#c6893e"), "tools": Color("#b6b9b1"), "hammer": Color("#d8b97c")
}

var game: Node3D
var sim
var landscape
var camera: Camera3D

var active := false
var actor: Node3D
var fallback_mesh: Node3D
var world_pos := Vector3.ZERO
var facing_dir := Vector3(0.0, 0.0, 1.0)
var cam_yaw := deg_to_rad(38.0)
var cam_pitch := 0.46
var cam_distance := 1.85
var cam_pivot := Vector3.ZERO

var saved_yaw := deg_to_rad(38.0)
var saved_zoom := 34.0
var saved_focus := Vector3.ZERO

var carried_parcel: Dictionary = {}
var pickup_flag := Vector2i(-1, -1)
var interact_cooldown := 0.0
var last_notice := ""
var notice_timer := 0.0

func setup(owner_game: Node3D, simulation, terrain_landscape = null):
	game = owner_game
	sim = simulation
	landscape = terrain_landscape
	if game != null and "camera" in game:
		camera = game.camera

func sample_height(x: float, z: float) -> float:
	if landscape != null and landscape.has_method("sample"):
		var h: float = landscape.sample(x, z)
		if is_finite(h):
			return h
	if sim != null:
		var cell := world_to_cell(Vector3(x, 0.0, z))
		if sim.tiles.has(cell):
			return float(sim.tiles[cell].height)
	return 0.0

func world_to_cell(pos: Vector3) -> Vector2i:
	return Hex.cell(Vector2(pos.x, pos.z))

func current_cell() -> Vector2i:
	return world_to_cell(world_pos)

func can_stand_at(pos: Vector3, from_cell: Vector2i = Vector2i(-999, -999)) -> bool:
	if sim == null or sim.tiles.is_empty():
		return false
	var cell := world_to_cell(pos)
	if not sim.tiles.has(cell):
		return false
	var tile: Dictionary = sim.tiles[cell]
	if bool(tile.get("water", false)):
		return false
	if sim.occupied.has(cell):
		return false
	if sim.has_method("foreign_occupied") and sim.foreign_occupied(cell):
		return false
	if from_cell != Vector2i(-999, -999) and sim.tiles.has(from_cell):
		var cur_valid: bool = not bool(sim.tiles[from_cell].get("water", false)) and not sim.occupied.has(from_cell)
		if cur_valid and absf(float(tile.height) - float(sim.tiles[from_cell].height)) > MAX_STEP_HEIGHT:
			return false
	return true

func find_spawn_cell(preferred: Vector2i = Vector2i(-1, -1)) -> Vector2i:
	var seeds: Array[Vector2i] = []
	if preferred != Vector2i(-1, -1):
		seeds.append(preferred)
	if sim != null:
		if sim.flags.has(sim.hq_flag):
			seeds.append(sim.hq_flag)
		seeds.append(sim.start)
	for base_cell in seeds:
		if not sim.tiles.has(base_cell):
			continue
		for radius in range(0, 7):
			for q in Hex.range_cells(base_cell, radius):
				if can_stand_at(cell_world(q)):
					return q
	return sim.start if sim != null else Vector2i.ZERO

func cell_world(cell: Vector2i) -> Vector3:
	var w := Hex.world(cell)
	return Vector3(w.x, sample_height(w.x, w.y), w.y)

func build_visual():
	clear_visual()
	if sim == null:
		return
	var tunic := Color("#c89342")
	if sim.culture == "highland":
		tunic = Color("#5b66a8")
	elif sim.culture == "river":
		tunic = Color("#3f968e")
	var worker = Worker.new()
	if worker != null and worker.has_method("setup"):
		add_child(worker)
		worker.setup(sim.culture, tunic)
		worker.lod_override = 1
		# Add a golden heraldic shoulder mantle so the player stands out clearly.
		if worker.torso != null:
			var cloak := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(0.31, 0.08, 0.24)
			cloak.mesh = box
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color("#e3bc5a")
			mat.roughness = 0.55
			cloak.material_override = mat
			cloak.position = Vector3(0.0, 0.27, -0.02)
			worker.torso.add_child(cloak)
		actor = worker
		return
	# Fallback primitive if Worker could not be constructed.
	fallback_mesh = Node3D.new()
	add_child(fallback_mesh)
	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.16
	cap.height = 0.65
	body.mesh = cap
	body.position = Vector3(0.0, 0.42, 0.0)
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = tunic
	body.material_override = bmat
	fallback_mesh.add_child(body)

func clear_visual():
	if is_instance_valid(actor):
		remove_child(actor)
		actor.queue_free()
	actor = null
	if is_instance_valid(fallback_mesh):
		remove_child(fallback_mesh)
		fallback_mesh.queue_free()
	fallback_mesh = null

func enter(spawn_cell: Vector2i = Vector2i(-1, -1)) -> bool:
	if sim == null or sim.tiles.is_empty():
		return false
	if active:
		return true
	var start_cell := find_spawn_cell(spawn_cell)
	world_pos = cell_world(start_cell)
	facing_dir = Vector3(0.0, 0.0, 1.0)
	if game != null:
		saved_yaw = float(game.yaw)
		saved_zoom = float(game.zoom)
		saved_focus = game.focus
		cam_yaw = saved_yaw
		if "camera" in game:
			camera = game.camera
	cam_pitch = 0.46
	cam_distance = 1.85
	cam_pivot = world_pos + Vector3(0.0, 0.30, 0.0)
	build_visual()
	if is_instance_valid(actor):
		actor.position = world_pos
	elif is_instance_valid(fallback_mesh):
		fallback_mesh.position = world_pos
	if camera != null:
		camera.projection = Camera3D.PROJECTION_PERSPECTIVE
		camera.fov = 58.0
		camera.near = 0.1
		camera.far = 300.0
		update_camera(1.0)
	active = true
	interact_cooldown = 0.0
	last_notice = ""
	notice_timer = 0.0
	return true

func exit():
	if not active:
		return
	if not carried_parcel.is_empty() and sim != null:
		sim.player_return_parcel(carried_parcel, pickup_flag, current_cell())
		carried_parcel = {}
		pickup_flag = Vector2i(-1, -1)
	active = false
	clear_visual()
	if camera != null:
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.far = 500.0
	if game != null:
		game.focus = Vector3(world_pos.x, 0.0, world_pos.z)
		game.yaw = saved_yaw
		game.zoom = saved_zoom
		game.target_zoom = saved_zoom
		game.zoom_anchor_active = false
		if game.has_method("update_camera"):
			game.update_camera()

func step_movement(move_input: Vector2, running: bool, dt: float) -> Vector3:
	var moved := Vector3.ZERO
	if move_input.length_squared() > 0.0001 and dt > 0.0:
		var inp := move_input.normalized()
		var right := Vector3(cos(cam_yaw), 0.0, -sin(cam_yaw))
		var forward := Vector3(-sin(cam_yaw), 0.0, -cos(cam_yaw))
		var wish_dir := (right * inp.x + forward * inp.y).normalized()
		var speed := RUN_SPEED if running else WALK_SPEED
		var delta := wish_dir * speed * dt
		var from_cell := current_cell()
		var candidate := Vector3(world_pos.x + delta.x, 0.0, world_pos.z + delta.z)
		if can_stand_at(candidate, from_cell):
			moved = delta
		else:
			var slide_x := Vector3(world_pos.x + delta.x, 0.0, world_pos.z)
			var slide_z := Vector3(world_pos.x, 0.0, world_pos.z + delta.z)
			if absf(delta.x) > 0.0001 and can_stand_at(slide_x, from_cell):
				moved = Vector3(delta.x, 0.0, 0.0)
			elif absf(delta.z) > 0.0001 and can_stand_at(slide_z, from_cell):
				moved = Vector3(0.0, 0.0, delta.z)
		if moved.length_squared() > 0.000001:
			world_pos.x += moved.x
			world_pos.z += moved.z
			facing_dir = Vector3(moved.x, 0.0, moved.z).normalized()
		else:
			facing_dir = wish_dir
	world_pos.y = sample_height(world_pos.x, world_pos.z)
	var actual_speed := moved.length() / maxf(dt, 0.001)
	update_visual_pose(dt, actual_speed)
	return world_pos

func update_visual_pose(dt: float, speed: float):
	var loaded := not carried_parcel.is_empty()
	if is_instance_valid(actor):
		actor.animate(world_pos, facing_dir, dt, speed, loaded)
		if loaded and actor.cargo != null and actor.cargo.get_child_count() > 0:
			var cube := actor.cargo.get_child(0) as MeshInstance3D
			if cube != null and cube.material_override is StandardMaterial3D:
				cube.material_override.albedo_color = RESOURCE_COLORS.get(String(carried_parcel.get("res", "")), Color("#d4b68a"))
	elif is_instance_valid(fallback_mesh):
		fallback_mesh.position = world_pos
		fallback_mesh.rotation.y = atan2(facing_dir.x, facing_dir.z)

func update_camera(dt: float):
	if camera == null:
		return
	var target_pivot := world_pos + Vector3(0.0, 0.30, 0.0)
	var blend := 1.0 if dt >= 0.99 else 1.0 - exp(-dt * 10.0)
	cam_pivot = cam_pivot.lerp(target_pivot, blend)
	var offset := Vector3(
		sin(cam_yaw) * cos(cam_pitch),
		sin(cam_pitch),
		cos(cam_yaw) * cos(cam_pitch)
	) * cam_distance
	var cam_pos := cam_pivot + offset
	var min_y := sample_height(cam_pos.x, cam_pos.z) + 0.65
	if cam_pos.y < min_y:
		cam_pos.y = min_y
	camera.position = cam_pos
	camera.look_at(cam_pivot, Vector3.UP)

func handle_input(event: InputEvent) -> bool:
	if not active:
		return false
	if game != null and game.has_method("typing_focus") and game.typing_focus():
		return false
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			exit()
			return true
		if event.keycode == KEY_E:
			interact()
			return true
	if event is InputEventMouseMotion and (Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE)):
		cam_yaw -= event.relative.x * 0.0065
		cam_pitch = clampf(cam_pitch + event.relative.y * 0.005, 0.18, 1.15)
		return true
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			cam_distance = clampf(cam_distance - 0.55, 3.2, 9.5)
			return true
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			cam_distance = clampf(cam_distance + 0.55, 3.2, 9.5)
			return true
	return false

func process_controls(dt: float):
	if not active:
		return
	if interact_cooldown > 0.0:
		interact_cooldown = maxf(0.0, interact_cooldown - dt)
	if notice_timer > 0.0:
		notice_timer = maxf(0.0, notice_timer - dt)
	var typing: bool = game != null and game.has_method("typing_focus") and game.typing_focus()
	var move_input := Vector2.ZERO
	var running := false
	if not typing:
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
			move_input.y += 1.0
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
			move_input.y -= 1.0
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			move_input.x -= 1.0
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			move_input.x += 1.0
		if Input.is_key_pressed(KEY_Q):
			cam_yaw += dt * 1.8
		if Input.is_key_pressed(KEY_C):
			cam_yaw -= dt * 1.8
		running = Input.is_key_pressed(KEY_SHIFT)
	step_movement(move_input, running, dt)
	update_camera(dt)

func good_label(res: String) -> String:
	return String(RESOURCE_NAMES.get(res, res))

func _dist_to_cell(cell: Vector2i) -> float:
	var w := Hex.world(cell)
	return Vector2(world_pos.x - w.x, world_pos.z - w.y).length()

func find_nearby_interaction() -> Dictionary:
	if sim == null or sim.tiles.is_empty():
		return {}
	var center := current_cell()
	var nearby := Hex.range_cells(center, 2)
	nearby.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return _dist_to_cell(a) < _dist_to_cell(b)
	)
	if not carried_parcel.is_empty():
		if sim.has_method("sanitize_player_parcel"):
			sim.sanitize_player_parcel(carried_parcel)
		var res_name := good_label(String(carried_parcel.get("res", "")))
		var dest_flag: Vector2i = sim.destination(carried_parcel)
		# Prefer dropping at the parcel's destination flag if in range.
		if sim.flags.has(dest_flag) and _dist_to_cell(dest_flag) <= INTERACT_RANGE:
			return {"kind": "drop", "cell": dest_flag, "direct": true, "label": "[E] %s direkt abliefern" % res_name}
		for p in nearby:
			if not sim.flags.has(p):
				continue
			if _dist_to_cell(p) <= INTERACT_RANGE:
				return {"kind": "drop", "cell": p, "direct": false, "label": "[E] %s an Fahne ablegen" % res_name}
		return {}
	# 1. Active construction site with paid phase
	var best_site := -1
	var best_site_dist := BUILD_RANGE
	for b in sim.buildings.values():
		if bool(b.get("done", true)):
			continue
		if not bool(b.get("phase_paid", false)) or not sim.crew.has(b.id) or b.has("crew_path"):
			continue
		var d := minf(_dist_to_cell(b.p), _dist_to_cell(b.flag))
		if d <= best_site_dist:
			best_site_dist = d
			best_site = int(b.id)
	if best_site >= 0:
		var site: Dictionary = sim.buildings[best_site]
		var site_name: String = sim.catalogue.get(site.type, {}).get("name", String(site.type))
		return {"kind": "build", "building_id": best_site, "cell": site.p, "label": "[E] Baustelle helfen: %s" % site_name}
	# 2. Pick up a ware from a nearby flag
	for p in nearby:
		if not sim.flags.has(p) or sim.flags[p].is_empty():
			continue
		if _dist_to_cell(p) <= INTERACT_RANGE:
			var top_res := String(sim.flags[p][0].get("res", ""))
			return {"kind": "pickup", "cell": p, "res": top_res, "label": "[E] Ware aufnehmen: %s" % good_label(top_res)}
	# 3. Chop a nearby tree
	for p in nearby:
		if not sim.tiles.has(p):
			continue
		var tile: Dictionary = sim.tiles[p]
		if int(tile.get("trees", 0)) <= 0 or bool(tile.get("water", false)):
			continue
		if sim.has_method("territory") and sim.territory(p) == 2:
			continue
		if _dist_to_cell(p) <= INTERACT_RANGE:
			return {"kind": "chop", "cell": p, "label": "[E] Baum fällen (+1 Holz)"}
	return {}

func interact() -> Dictionary:
	if game != null and "current_speed" in game and float(game.current_speed) <= 0.0:
		set_notice("Spiel ist pausiert")
		return {"ok": false, "reason": "paused"}
	var action := find_nearby_interaction()
	if action.is_empty():
		set_notice("Nichts zum Interagieren in der Nähe")
		return {"ok": false, "reason": "nothing_nearby"}
	var kind := String(action.kind)
	if kind in ["build", "chop"] and interact_cooldown > 0.0:
		return {"ok": false, "reason": "cooldown"}
	match kind:
		"pickup":
			var res: Dictionary = sim.player_pickup_from_flag(action.cell)
			if bool(res.get("ok", false)):
				carried_parcel = res.parcel
				pickup_flag = action.cell
				set_notice("Aufgenommen: %s" % good_label(String(carried_parcel.res)))
			else:
				set_notice(String(res.get("message", "Aufnehmen nicht möglich")))
			return res
		"drop":
			var res: Dictionary = sim.player_drop_at_flag(action.cell, carried_parcel)
			if bool(res.get("ok", false)):
				var label := good_label(String(carried_parcel.res))
				carried_parcel = {}
				pickup_flag = Vector2i(-1, -1)
				set_notice("Geliefert: %s" % label if bool(res.get("delivered", false)) else "Abgelegt: %s" % label)
			else:
				set_notice(String(res.get("message", "Fahne ist voll")))
			return res
		"build":
			var res: Dictionary = sim.player_help_construction(int(action.building_id), 0.75)
			if bool(res.get("ok", false)):
				interact_cooldown = INTERACT_COOLDOWN
				set_notice("Baustelle vorangebracht" if not bool(res.get("completed", false)) else "Gebäude fertiggestellt!")
			else:
				set_notice(String(res.get("message", "Baustelle wartet auf Material")))
			return res
		"chop":
			var res: Dictionary = sim.player_chop_tree(action.cell)
			if bool(res.get("ok", false)):
				interact_cooldown = INTERACT_COOLDOWN
				if res.has("parcel") and not res.parcel.is_empty():
					carried_parcel = res.parcel
					pickup_flag = sim.hq_flag
					set_notice("Baum gefällt · Trägt 1 × Holz")
				else:
					set_notice("Baum gefällt (+1 Holz im Lager)")
			else:
				set_notice(String(res.get("message", "Baum kann nicht gefällt werden")))
			return res
	return {"ok": false, "reason": "unknown"}

func set_notice(msg: String):
	last_notice = msg
	notice_timer = 2.2

func hud_hint_text() -> String:
	var parts: Array[String] = []
	if not carried_parcel.is_empty():
		parts.append("Trägt: %s" % good_label(String(carried_parcel.get("res", ""))))
	var action := find_nearby_interaction()
	if not action.is_empty():
		parts.append(String(action.label))
	if notice_timer > 0.0 and last_notice != "":
		parts.append(last_notice)
	var top := "  ·  ".join(parts)
	var controls := "WASD/Pfeile Gehen · Shift Rennen · Rechtsklick/Q/C Drehen · E Interagieren · F/Esc Übersicht"
	return (top + "\n" + controls) if top != "" else controls
