extends SceneTree
const Sim = preload("res://simulation.gd")
const Hex = preload("res://hex_grid.gd")
const Avatar = preload("res://player_avatar.gd")
const AI = preload("res://ai_controller.gd")

func _init():
	run()
	quit()

func find_flat_cell(s, origin: Vector2i, radius: int, want_tree: bool = false) -> Vector2i:
	for r in range(1, radius + 1):
		for q in Hex.range_cells(origin, r):
			if not s.tiles.has(q):
				continue
			var t: Dictionary = s.tiles[q]
			if bool(t.water) or s.occupied.has(q) or s.flags.has(q):
				continue
			if want_tree and int(t.trees) <= 0:
				continue
			if not want_tree and int(t.trees) > 0:
				continue
			return q
	return Vector2i(-1, -1)

func run():
	var s = Sim.new()
	s.setup("alpine", 2026, 64)
	var av = Avatar.new()
	get_root().add_child(av)
	av.setup(null, s, null)

	# 1. Enter spawns on valid non-water, non-occupied hex cell near HQ
	assert(av.enter())
	var spawn_cell: Vector2i = av.current_cell()
	assert(s.tiles.has(spawn_cell))
	assert(not bool(s.tiles[spawn_cell].water))
	assert(not s.occupied.has(spawn_cell))
	assert(Hex.distance(spawn_cell, s.hq_flag) <= 3)
	print("PASS spawn on valid hex cell near HQ: ", spawn_cell)

	# 2. Movement on grid, running faster than walking, height following, water/building blocking
	var open_cell := Vector2i(-1, -1)
	for radius in range(1, 9):
		for q in Hex.range_cells(s.hq_flag, radius):
			var e: Vector2i = q + Vector2i(1, 0)
			if not s.tiles.has(q) or not s.tiles.has(e):
				continue
			if bool(s.tiles[q].water) or s.occupied.has(q) or s.flags.has(q) or int(s.tiles[q].trees) > 0:
				continue
			if bool(s.tiles[e].water) or s.occupied.has(e) or s.flags.has(e):
				continue
			open_cell = q
			break
		if open_cell != Vector2i(-1, -1):
			break
	assert(open_cell != Vector2i(-1, -1))
	# Ensure open_cell and its east neighbor are flat walkable land
	var east := open_cell + Vector2i(1, 0)
	# Keep the original terrain so later road checks stay valid.
	var open_height := float(s.tiles[open_cell].height)
	var east_height := float(s.tiles[east].height)
	s.tiles[open_cell].water = false
	s.tiles[east].water = false
	av.world_pos = av.cell_world(open_cell)
	av.cam_yaw = 0.0
	var p0: Vector3 = av.world_pos
	var p_walk: Vector3 = av.step_movement(Vector2(1.0, 0.0), false, 0.1)
	var walk_dist := Vector2(p_walk.x - p0.x, p_walk.z - p0.z).length()
	av.world_pos = p0
	var p_run: Vector3 = av.step_movement(Vector2(1.0, 0.0), true, 0.1)
	var run_dist := Vector2(p_run.x - p0.x, p_run.z - p0.z).length()
	assert(walk_dist > 0.10 and run_dist > walk_dist * 1.5)
	assert(is_equal_approx(av.world_pos.y, av.sample_height(av.world_pos.x, av.world_pos.z)))
	# Water blocks movement
	s.tiles[east].water = true
	assert(not av.can_stand_at(av.cell_world(east), open_cell))
	# Occupied HQ cell blocks movement
	assert(not av.can_stand_at(av.cell_world(s.start), open_cell))
	s.tiles[east].water = false
	s.tiles[open_cell].height = open_height
	s.tiles[east].height = east_height
	print("PASS movement, run speed, height follow, and water/building collision")

	# 3. Chopping a tree reduces trees, gives carried wood parcel, and dropping at HQ delivers it
	var tree_cell := find_flat_cell(s, s.hq_flag, 12, true)
	if tree_cell == Vector2i(-1, -1):
		tree_cell = east
		s.tiles[tree_cell].trees = 2
	var trees_before := int(s.tiles[tree_cell].trees)
	var wood_before := int(s.stock.get("wood", 0))
	av.world_pos = av.cell_world(tree_cell)
	# Make sure no flag is right on top of tree_cell so chop is selected
	var chop_res: Dictionary = av.interact()
	assert(bool(chop_res.get("ok", false)))
	assert(int(s.tiles[tree_cell].trees) == trees_before - 1)
	assert(not av.carried_parcel.is_empty() and String(av.carried_parcel.res) == "wood")
	# Walk to HQ flag and deliver
	av.world_pos = av.cell_world(s.hq_flag)
	var drop_res: Dictionary = av.interact()
	assert(bool(drop_res.get("ok", false)) and bool(drop_res.get("delivered", false)))
	assert(av.carried_parcel.is_empty())
	assert(int(s.stock.get("wood", 0)) == wood_before + 1)
	print("PASS tree chopping and wood delivery to HQ")

	# 4. Carry ware from flag to building flag (consistent with logistics & receipts)
	var site_cell := Vector2i(-1, -1)
	var site_rot := 0
	for q in Hex.range_cells(s.hq_flag, 9):
		for rot in range(6):
			if s.placement("sawmill", q, rot) == "":
				site_cell = q
				site_rot = rot
				break
		if site_cell != Vector2i(-1, -1):
			break
	assert(site_cell != Vector2i(-1, -1))
	var b_id: int = s.place("sawmill", site_cell, site_rot)
	assert(b_id > 1)
	var b_flag: Vector2i = s.buildings[b_id].flag
	var planner = AI.new()
	planner.ai = s
	var road_path: Array = planner.route_to_network(b_flag, s.building_cells(s.buildings[b_id]))
	assert(not road_path.is_empty())
	assert(s.connect_road(road_path))
	# Create a real shipment of 1 board from HQ flag to the sawmill flag
	var sent: int = s.shipment(s.hq_flag, b_flag, "boards", 1, b_id)
	assert(sent == 1)
	s.buildings[b_id].requested["boards"] = int(s.buildings[b_id].requested.get("boards", 0)) + 1
	var hq_flag_count_before: int = s.flags[s.hq_flag].size()
	var site_boards_before: int = int(s.buildings[b_id].stock.get("boards", 0))
	av.world_pos = av.cell_world(s.hq_flag)
	var pick_res: Dictionary = av.interact()
	assert(bool(pick_res.get("ok", false)))
	assert(s.flags[s.hq_flag].size() == hq_flag_count_before - 1)
	var parcel_id: int = int(av.carried_parcel.id)
	# Carry to sawmill flag and drop
	av.world_pos = av.cell_world(b_flag)
	var deliver_res: Dictionary = av.interact()
	assert(bool(deliver_res.get("ok", false)) and bool(deliver_res.get("delivered", false)))
	assert(int(s.buildings[b_id].stock.get("boards", 0)) == site_boards_before + 1)
	assert(s.receipts.has(parcel_id))
	print("PASS flag-to-building ware transport with valid receipt")

	# 5. Speeding up construction site: rejected before phase_paid, works once paid
	var b: Dictionary = s.buildings[b_id]
	var early_help: Dictionary = s.player_help_construction(b_id, 0.75)
	assert(not bool(early_help.get("ok", false)))
	# Let simulation dispatch builder and pay phase 0
	for res_key in s.catalogue[b.type].cost:
		b.stock[res_key] = int(s.catalogue[b.type].cost[res_key])
	for _i in range(200):
		s.tick(0.1)
		if bool(b.get("phase_paid", false)) and s.crew.has(b_id) and not b.has("crew_path"):
			break
	assert(bool(b.get("phase_paid", false)) and s.crew.has(b_id) and not b.has("crew_path"))
	var prog_before: float = float(b.progress)
	var phase_before: int = int(b.phase)
	av.interact_cooldown = 0.0
	av.world_pos = av.cell_world(b.flag)
	var help_res: Dictionary = av.interact()
	assert(bool(help_res.get("ok", false)))
	assert(float(b.progress) > prog_before or int(b.phase) > phase_before)
	print("PASS construction site speedup respects phase_paid and advances progress")

	# 6. Exiting walk mode while carrying a parcel returns it without losing goods
	var sent2: int = s.shipment(s.hq_flag, b_flag, "stone", 1, b_id)
	assert(sent2 == 1)
	av.world_pos = av.cell_world(s.hq_flag)
	var pick2: Dictionary = av.interact()
	assert(bool(pick2.get("ok", false)))
	assert(not av.carried_parcel.is_empty())
	var hq_before_exit: int = s.flags[s.hq_flag].size()
	av.exit()
	assert(not av.active)
	assert(av.carried_parcel.is_empty())
	assert(s.flags[s.hq_flag].size() == hq_before_exit + 1)
	print("PASS exit safely returns carried parcel")

	av.queue_free()
	print("ALL_PLAYER_AVATAR_TESTS_PASS")
