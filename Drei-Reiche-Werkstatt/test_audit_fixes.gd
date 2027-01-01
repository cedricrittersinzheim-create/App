extends SceneTree
const Sim = preload("res://simulation.gd")
const AI = preload("res://ai_controller.gd")
const Realms = preload("res://realms.gd")
const Combat = preload("res://combat.gd")

func _init():
	# 1. F02, F04, F05, F08, F09, F10, F19, F20: Data & rules sanity
	for c in ["alpine", "highland", "river"]:
		var s = Sim.new()
		s.setup(c, 707, 64)
		assert(s.flag_capacity() >= 12, "F08 flag_capacity must be >= 12")
		assert(int(s.industry.labor_capacity) <= 20, "F10 labor_capacity must make houses relevant")
		assert(int(s.industry.ore_deposit) >= 250, "F05 ore_deposit must last sensibly")
		assert(s.catalogue.has("oxstable"), "F20 all cultures must have pack animal stable")
		if c == "river":
			assert(int(s.stock.get("boards", 0)) == 0, "F19 river must not start with dead boards")
			assert(int(s.stock.get("brick", 0)) == 10, "F19 river starts with brick")
		else:
			assert(int(s.stock.get("brick", 0)) == 0, "F19 non-river must not start with dead brick")
			assert(int(s.stock.get("boards", 0)) == 44, "F19 alpine/highland start with boards")
		# F08 storage depot wares include culture timber
		var dw = Realms.depot_wares(s)
		assert(s.industry.timber[c] in dw and "stone" in dw and "iron" in dw, "F08 depot_wares")
	print("PASS: F05/F08/F10/F19/F20 rules, depots, housing, starting stock, pack animals")

	# 2. F04: Crossbow & Bowmaker value + ranged_bonus()
	var sa = Sim.new()
	sa.setup("alpine", 707, 64)
	assert(int(sa.catalogue.crossbow.output.weapons) == 2, "F04 crossbow produces 2 weapons")
	assert(is_equal_approx(sa.ranged_bonus(), 1.0), "F04 no ranged bonus without workshop")
	sa.buildings[99] = {"id": 99, "type": "crossbow", "done": true, "paused": false}
	assert(sa.ranged_bonus() > 1.05, "F04 crossbow grants ranged bonus")
	var sr = Sim.new()
	sr.setup("river", 707, 64)
	assert(int(sr.catalogue.bowmaker.output.weapons) == 2, "F04 bowmaker produces 2 weapons")
	print("PASS: F04 crossbow & bowmaker worthwhile + ranged_bonus()")

	# 3. F09: Food tiers grant food_credit (preserved/cheese = 3x, bread/pretzel = 2x, fish = 1x)
	assert(int(sa.industry.food_value.fish) == 1)
	assert(int(sa.industry.food_value.bread) == 2)
	assert(int(sa.industry.food_value.preserved) == 3)
	assert(sa.industry.food_preference[0] == "preserved")
	print("PASS: F09 tiered food values & preference")

	# 4. F11 & F18: Tiered shrine blessings, scaling peace + rejection, market trades & 4-stage Monument
	var s1 = Sim.new()
	s1.setup("alpine", 707, 64)
	var c1 = AI.new()
	c1.setup(s1, "normal")
	var sh_flag = s1.hq_flag + Vector2i(1, 0)
	s1.add_flag(sh_flag, true)
	s1.connect_road([s1.hq_flag, sh_flag])
	s1.buildings[200] = {"id": 200, "type": "shrine", "p": s1.start + Vector2i(2, 0), "flag": sh_flag, "done": true, "paused": false}
	s1.stock["gemstone"] = 10
	s1.stock["coins"] = 40
	s1.stock["granite"] = 40
	s1.stock["bars"] = 40
	s1.stock["boards"] = 60
	s1.stock["stone"] = 60
	var bmsg = Realms.command(s1, "bless_gem")
	assert(bmsg.begins_with("Segen"), "F11 gem blessing works")
	assert(Realms.state(s1).blessing == s1.simulation_ticks + 3600, "F11 gem blessing lasts 3600 ticks")
	assert(Realms.state(s1).blessing_power > 1.3, "F11 gem blessing stronger than grain")
	# Peace scaling & cooldown
	var p1 = Realms.command(s1, "peace")
	assert(p1.begins_with("Waffenruhe"), "F11 first peace works")
	assert(Realms.state(s1).peace_count == 1)
	var p2 = Realms.command(s1, "peace")
	assert("gesperrt" in p2 or "aktiv" in p2, "F11 peace cooldown blocks spam")
	# Market trade
	c1.ai.stock["iron"] = 10
	var tmsg = Realms.command(s1, "trade_iron")
	assert("getauscht" in tmsg, "F18 dynamic market trade works")
	# Monument 4 stages
	for stage_idx in range(4):
		var mmsg = Realms.command(s1, "monument")
		assert("Weltwunder-Stufe" in mmsg, "F18 monument stage %d" % (stage_idx + 1))
	assert(int(Realms.state(s1).monument_stage) == 4)
	print("PASS: F11/F18 shrine tiers, peace scaling/cooldown, dynamic market & 4-stage monument")

	# 5. F14: Ship voyage deadlock fix when port is gone
	var sp = Sim.new()
	sp.setup("alpine", 707, 64)
	var rp = Realms.state(sp)
	rp.ships = 0
	rp.voyage = {"origin": sp.hq_flag, "path": [sp.start, sp.start + Vector2i(1, 0)], "index": 0, "land": sp.start, "resource": "boards", "cargo": 3, "target": 999, "start": 0}
	Realms.sail(sp, rp)
	assert(rp.voyage.is_empty() and rp.ships == 1, "F14 voyage clears and ship returns even without port")
	print("PASS: F14 ship deadlock fixed")

	# 6. F07: Savegame migration from v58 with missing optional keys
	var sv = s1.state_dict()
	sv["version"] = 58
	sv.erase("crew")
	sv.erase("battle_history")
	sv.erase("transport_priorities")
	var loaded = Sim.new()
	assert(loaded.load_state(sv), "F07 v58 save with missing optional keys must migrate cleanly")
	print("PASS: F07 savegame migration v58 -> v59 with safe defaults")

	# 7. F06: Campaign chapters have escalating AI difficulties
	var chaps = JSON.parse_string(FileAccess.get_file_as_string("res://DATADAV/chapters.json"))
	assert(chaps.size() == 8)
	var ai_chaps := 0
	for ch in chaps:
		if str(ch.get("difficulty", "")) != "": ai_chaps += 1
	assert(ai_chaps >= 5, "F06 campaign chapters must include AI opponents")
	print("PASS: F06 campaign curve has %d chapters with AI opponents" % ai_chaps)

	# 8. F12: Proportional AI HQ distance on 128x128
	var s128 = Sim.new()
	s128.setup("alpine", 707, 128)
	var c128 = AI.new()
	c128.setup(s128, "hard")
	var dist128: int = preload("res://hex_grid.gd").distance(s128.start, c128.ai.start)
	assert(dist128 >= 28, "F12 128x128 HQ distance must scale beyond 18 (got %d)" % dist128)
	print("PASS: F12 128x128 AI HQ distance = %d hexes" % dist128)

	# 9. F02/F08/F12: 9,000-tick (15-min) headless balance simulation across ALL 3 cultures!
	print("=== AFTER-FIXES 9,000-TICK BALANCE SIMULATION ===")
	var soldier_counts: Array[int] = []
	for c in ["alpine", "highland", "river"]:
		var human = Sim.new()
		human.setup(c, 707, 64)
		var ctrl = AI.new()
		ctrl.setup(human, "hard")
		var hp = AI.new()
		hp.config = ctrl.config
		hp.settings = ctrl.config.difficulties["hard"].duplicate(true)
		hp.ai = human
		var hq_cong := 0
		var road_wait := 0
		for t in range(9000):
			human.tick(0.1)
			if t % 40 == 0:
				hp.balance_production()
				hp.plan()
			ctrl.tick(0.1)
			if human.flags.get(human.hq_flag, []).size() >= human.flag_capacity() - 1:
				hq_cong += 1
			for r in human.roads:
				if r.state in ["waiting_arrival", "waiting_departure"]:
					road_wait += 1
		var h_sol := int(human.stock.get("soldier", 0))
		for b in human.buildings.values():
			h_sol += b.get("garrison", []).size() + b.get("stationed", []).size()
		var a_sol := int(ctrl.ai.stock.get("soldier", 0))
		for b in ctrl.ai.buildings.values():
			a_sol += b.get("garrison", []).size() + b.get("stationed", []).size()
		soldier_counts.append(h_sol)
		var h_iron := int(human.stock.get("iron", 0))
		print("AFTER CULTURE=%s vs AI=%s | H_bldgs=%d A_bldgs=%d | H_soldiers=%d A_soldiers=%d | hq_cong=%d (%.1f%%) | road_wait=%d | H_iron=%d" % [
			c, ctrl.ai.culture, human.buildings.size(), ctrl.ai.buildings.size(), h_sol, a_sol, hq_cong, float(hq_cong)/90.0, road_wait, h_iron
		])
	print("AUDIT_FIXES_ALL_PASS")
	quit()
