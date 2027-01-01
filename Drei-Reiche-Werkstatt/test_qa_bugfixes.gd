extends SceneTree
const Sim = preload("res://simulation.gd")
const AI = preload("res://ai_controller.gd")
const Endless = preload("res://endless.gd")
const Realms = preload("res://realms.gd")
const Avatar = preload("res://player_avatar.gd")
const Hex = preload("res://hex_grid.gd")

func _initialize():
	call_deferred("run")

func run():
	# 1. Mutual annihilation in AI battles must NOT leave occupied=true with empty garrison
	var h1 := Sim.new()
	h1.setup("alpine", 111, 64)
	var c1 := AI.new()
	c1.setup(h1, "hard")
	var tid := -1
	for p in Hex.range_cells(c1.ai.start, 6):
		tid = c1.ai.place("tower", p, 0)
		if tid > 0: break
	assert(tid > 0)
	var tb: Dictionary = c1.ai.buildings[tid]
	tb.done = true
	tb.occupied = true
	tb.garrison = [{"id": 901, "rank": 1, "hp": 1}]
	c1.battles.append({
		"id": 99, "side": 1, "reclaim": false, "source": 1, "target": tid,
		"path": [h1.start, tb.p], "distance": 1.0, "duel": 10.0,
		"units": [{"id": 902, "rank": 1, "hp": 1}], "state": "duel"
	})
	c1.advance_battles(0.1)
	assert(not tb.occupied and tb.garrison.is_empty() and c1.battles.is_empty())
	print("PASS 1: AI mutual-kill clears occupied flag on empty tower")

	# 2. Solo simulation advance_battles: orphan battle returns troops; mutual kill erases empty enemy_post
	var s2 := Sim.new()
	s2.setup("alpine", 222, 64)
	var soldiers_before := int(s2.stock.get("soldier", 0))
	s2.battles.append({"id": 1, "source": 1, "target": Vector2i(1, 1), "path": [s2.start, Vector2i(1, 1)], "distance": 0.0, "duel": 0.0, "troops": [s2.new_soldier()], "state": "march"})
	s2.advance_battles(0.1)
	assert(s2.battles.is_empty() and int(s2.stock.get("soldier", 0)) == soldiers_before + 1)
	var ep_pos := Vector2i(15, 15)
	s2.enemy_posts[ep_pos] = {"p": ep_pos, "owner": 1, "radius": 4.0, "garrison": [{"id": 801, "rank": 1, "hp": 1}], "burned": false}
	s2.battles.append({"id": 2, "source": 1, "target": ep_pos, "path": [s2.start, ep_pos], "distance": 1.0, "duel": 10.0, "troops": [{"id": 802, "rank": 1, "hp": 1}], "state": "duel"})
	s2.advance_battles(0.1)
	assert(s2.battles.is_empty() and not s2.enemy_posts.has(ep_pos))
	print("PASS 2: Solo advance_battles orphan cleanup & mutual-kill enemy_post removal")

	# 3. Walk mode: target demolished mid-carry redirects parcel to HQ (no orphan on flag)
	var s3 := Sim.new()
	s3.setup("alpine", 2027, 64)
	var helper := AI.new()
	helper.config = JSON.parse_string(FileAccess.get_file_as_string("res://DATADAV/ai.json"))
	helper.settings = helper.config.difficulties.normal.duplicate(true)
	helper.ai = s3
	assert(helper.try_build("wood"))
	var b_id := -1
	for id in s3.buildings:
		if int(id) > 1: b_id = int(id); break
	assert(b_id > 1)
	for _i in range(40):
		s3.tick(0.1)
		if not s3.flags[s3.hq_flag].is_empty(): break
	var pick: Dictionary = s3.player_pickup_from_flag(s3.hq_flag)
	assert(bool(pick.get("ok", false)))
	var parcel: Dictionary = pick.parcel
	s3.dismantle(int(parcel.target))
	var drop: Dictionary = s3.player_drop_at_flag(s3.hq_flag, parcel)
	assert(bool(drop.get("ok", false)) and bool(drop.get("delivered", false)))
	for p in s3.flags[s3.hq_flag]:
		assert(int(p.get("target", 1)) == 1 or s3.buildings.has(int(p.target)))
	print("PASS 3: Walk mode parcel sanitized when target building demolished mid-carry")

	# 4. Dismantling unconnected building returns parcels sitting on its flag
	var wood_before := int(s3.stock.get("wood", 0))
	var placed := -1
	for p in Hex.range_cells(s3.start, 6):
		placed = s3.place("wood", p, 0)
		if placed > 0:
			var pf: Vector2i = s3.buildings[placed].flag
			if s3.flags.has(pf) and s3.graph.adjacency.get(pf, []).is_empty():
				s3.flags[pf].append({"id": s3.next_parcel_id, "res": "wood", "n": 1, "target": 1, "dest": s3.hq_flag, "path": [], "route_rev": -1, "reserved": null})
				s3.next_parcel_id += 1
				s3.dismantle(placed)
				break
			else:
				s3.dismantle(placed)
				placed = -1
	assert(placed > 0 and int(s3.stock.get("wood", 0)) > wood_before)
	print("PASS 4: Dismantling unconnected building returns parcels on its flag")

	# 5. load_state deep-copies mutable dicts and resets rival_ref
	var s5 := Sim.new()
	s5.setup("river", 555, 64)
	var c5 := AI.new()
	c5.setup(s5, "easy")
	var snap: Dictionary = s5.state_dict()
	var s5_loaded := Sim.new()
	s5_loaded.rival_ref = weakref(c5.ai)
	assert(s5_loaded.load_state(snap))
	assert(s5_loaded.rival() == null)
	var w0 := int(s5_loaded.stock.get("wood", 0))
	s5.stock["wood"] = w0 + 500
	assert(int(s5_loaded.stock.get("wood", 0)) == w0)
	print("PASS 5: load_state deep-copy & rival_ref reset")

	# 6. Walk mode save/load preserves carried parcel, pause blocks interact, co-op exits walk mode
	var g = load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.set_process(false)
	g.toggle_walk_mode()
	assert(g.is_walk_mode())
	g.current_speed = 0.0
	var pause_res: Dictionary = g.player_avatar.interact()
	assert(not bool(pause_res.get("ok", false)) and String(pause_res.get("reason", "")) == "paused")
	g.current_speed = 1.0
	var chop_cell := Vector2i(-1, -1)
	for p in Hex.range_cells(g.sim.start, 8):
		if g.sim.tiles.has(p) and int(g.sim.tiles[p].trees) > 0 and not g.sim.tiles[p].water:
			chop_cell = p
			break
	assert(chop_cell != Vector2i(-1, -1))
	var cres: Dictionary = g.sim.player_chop_tree(chop_cell)
	assert(bool(cres.get("ok", false)) and cres.has("parcel"))
	g.player_avatar.carried_parcel = cres.parcel
	g.player_avatar.pickup_flag = g.sim.hq_flag
	var w_pre := int(g.sim.stock.get("wood", 0))
	var save_path := "user://qa_bugfixes_walk.save"
	assert(g.save_current_world(save_path))
	g.load_saved_world(save_path)
	var w_post := int(g.sim.stock.get("wood", 0))
	var flag_wood := 0
	for fp in g.sim.flags:
		for pr in g.sim.flags[fp]:
			if pr.res == "wood": flag_wood += 1
	assert(w_post + flag_wood > w_pre)
	g.toggle_walk_mode()
	assert(g.is_walk_mode())
	g.menu_m7.front.network.start_host()
	assert(not g.is_walk_mode())
	g.menu_m7.front.network.stop()
	assert(g.menu_m7.front.network.pending_cmds.is_empty() and g.menu_m7.front.network.last_struct_key == "")
	print("PASS 6: Walk mode pause guard, save/load parcel preservation, co-op exit & cleanup")

	# 7. Endless mode hybrid ore+stone check & A* army_path correctness + perf
	var h7 := Sim.new()
	h7.setup("river", 9999, 128)
	var c7 := AI.new()
	c7.setup(h7, "hard")
	Endless.enable(h7, c7)
	var t_regen0 := Time.get_ticks_usec()
	Endless.regenerate_resources(h7, {})
	var regen_ms := float(Time.get_ticks_usec() - t_regen0) / 1000.0
	for p in h7.tiles:
		assert(not (h7.tiles[p].ore != "" and h7.stone_reserves.has(p)))
	var t_path0 := Time.get_ticks_usec()
	var ap: Array = h7.army_path(h7.start, c7.ai.start)
	var path_ms := float(Time.get_ticks_usec() - t_path0) / 1000.0
	assert(ap.size() >= 2 and ap.front() == h7.start and ap.back() == c7.ai.start)
	assert(regen_ms < 120.0 and path_ms < 100.0)
	print("PASS 7: Endless regen (%.1f ms) & A* army_path (%.1f ms, len=%d) on 128x128" % [regen_ms, path_ms, ap.size()])

	print("QA_BUGFIXES_ALL_PASS")
	quit(0)
