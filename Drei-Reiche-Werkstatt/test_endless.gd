extends SceneTree
const Hex=preload("res://hex_grid.gd")
const Sim=preload("res://simulation.gd")
const AI=preload("res://ai_controller.gd")
const Realms=preload("res://realms.gd")
const Endless=preload("res://endless.gd")
const Menu=preload("res://menu_m7.gd")

class Fixture extends Node3D:
	var sim=Sim.new()
	var rival_controller=AI.new()
	var landscape=preload("res://landscape.gd").new()
	var weather=preload("res://weather.gd").new()
	var weather_choice=OptionButton.new()
	var current_speed:=1.
	var focus:=Vector3.ZERO
	var yaw:=0.66
	var zoom:=34.0
	var target_zoom:=34.0
	var status:=Label.new()
	var zoom_anchor_active:=false
	var last_level=""
	var menu
	func _ready():
		add_child(status)
		for v in ["Sonnig","Bewölkt","Regen"]:weather_choice.add_item(v)
		add_child(weather_choice)
		add_child(weather)
		reset_world("alpine",2026,64)
	func reset_world(c:String,seed:int,size:int,_init:bool=true,level:String="",origin:=Vector2i(-1,-1)):
		sim=Sim.new();sim.setup(c,seed,size,origin);last_level=level
		rival_controller=AI.new()
		if level!="":rival_controller.setup(sim,level)
		var w:=Hex.world(sim.start)
		focus=Vector3(w.x,0,w.y)
	func update_camera():pass
	func rebuild():pass
	func zoom_at(_position:Vector2,scale:float):zoom=clampf(zoom*scale,8.,80.)
	func load_saved_world():
		var other=Sim.new()
		if other.load_game("user://endless-menu-test.save"):
			sim=other
			rival_controller=AI.new()
			rival_controller.restore(sim,sim.saved_extras.get("opponent",{}))
			menu.restore(sim.saved_extras.get("menu_m7",{}))

func _initialize():call_deferred("run")

func step(player,controller,n:int):
	for _i in range(n):
		player.tick(.1)
		controller.tick(.1)

func verify_sync_and_invariants(player,controller):
	var a=controller.ai
	var r=Realms.state(player)
	assert(r.result=="", "Endless mode must never set a victory/defeat result")
	assert(Endless.is_enabled(player))
	for s in [player,a]:
		for k in s.stock:
			assert(int(s.stock[k])>=0 and int(s.stock[k])<=s.storage_limit(1))
	for p in a.flags:
		assert(a.flag_used(p)<=a.flag_capacity())
	for p in a.tiles:
		for key in ["height","water","trees","rock","ore","reserve"]:
			assert(a.tiles[p][key]==player.tiles[p][key], "Tile desync at %s key %s"%[str(p),key])

func run():
	# 1. Menu entry "Endlosspiel" & save/load via menu
	var fixture:=Fixture.new();root.add_child(fixture)
	await process_frame
	var menu=Menu.new();fixture.add_child(menu);menu.setup(fixture,true);fixture.menu=menu
	await process_frame
	assert(menu.mode_buttons.has("endless"))
	assert(menu.mode_buttons.endless.text=="Endlosspiel")
	menu.mode_buttons.endless.pressed.emit()
	assert(menu.selected_mode=="endless")
	assert(menu.size_choice.selected==1, "Endless should default to 128x128 large map")
	assert(not menu.difficulty_choice.disabled)
	assert(menu.victory_rule.selected==1 and menu.victory_rule.disabled)
	menu.culture_choice.select(0);menu.size_choice.select(0);menu.seed_choice.value=4242;menu.difficulty_choice.select(0)
	menu.start_mode()
	assert(not menu.is_open() and menu.current_mode=="endless")
	assert(fixture.sim.culture=="alpine" and fixture.sim.seed_value==4242 and fixture.sim.size==64)
	assert(fixture.rival_controller.active and fixture.rival_controller.difficulty=="easy")
	assert(Endless.is_enabled(fixture.sim) and Realms.state(fixture.sim).endless)
	assert(int(fixture.sim.industry.autosave_ticks)==3000)
	print("PASS Endless menu entry starts seeded map with AI and endless rules")

	# 2. Resource regeneration under deliberate depletion
	var player=fixture.sim
	var c=fixture.rival_controller
	for p in player.tiles:
		if player.tiles[p].trees>0:
			player.tiles[p].trees=0
			player.touch_resource(p)
		if player.tiles[p].ore!="":
			player.tiles[p].reserve=0
			player.touch_resource(p)
		if player.tiles[p].rock and player.tiles[p].ore=="":
			player.tiles[p].rock=false
			player.stone_reserves.erase(p)
			player.touch_resource(p)
	step(player,c,Endless.REGEN_INTERVAL+20)
	verify_sync_and_invariants(player,c)
	var tree_sum:=0
	var active_ores:Dictionary={}
	var stone_sum:=0
	for p in player.tiles:
		var t=player.tiles[p]
		tree_sum+=int(t.trees)
		if t.ore!="" and int(t.reserve)>0:active_ores[t.ore]=int(active_ores.get(t.ore,0))+1
		if player.stone_reserves.has(p):stone_sum+=int(player.stone_reserves[p])
	assert(tree_sum>0, "Trees must regenerate")
	assert(active_ores.size()==player.ore_types.size(), "All ore types must remain available")
	assert(stone_sum>0, "Stone reserves must regenerate")
	print("PASS Resource regeneration after total depletion: trees=",tree_sum," ore_types=",active_ores.size()," stone=",stone_sum)

	# 3. Long-run endless simulation (3 in-game hours = 108,000 ticks)
	var sim2=Sim.new()
	sim2.setup("river",2027,64)
	var c2=AI.new()
	c2.setup(sim2,"easy")
	Endless.enable(sim2,c2)
	var base_interval:=float(c2.base_settings.interval)
	var base_max_b:=int(c2.base_settings.max_buildings)
	assert(not bool(c2.base_settings.aggression))
	var now:=Time.get_ticks_msec()
	# 18 blocks * 6000 ticks = 108,000 ticks = 3.0 in-game hours (well past military deadline_ticks)
	for block in range(18):
		step(sim2,c2,6000)
		verify_sync_and_invariants(sim2,c2)
		if (block+1)%6==0:print("  hour ",(block+1)/6," ticks=",sim2.simulation_ticks," tier=",c2.endless_tier," events=",Realms.state(sim2).endless_events.size()," ai_b=",c2.ai.buildings.size()," ai_rec=",c2.ai.receipts.size())
	var r2=Realms.state(sim2)
	assert(sim2.simulation_ticks==108000)
	assert(r2.result=="", "Must not end after 3 in-game hours")
	assert(r2.endless_events.size()>=10, "Periodic events must occur")
	assert(int(r2.regen_count)>=150, "Periodic resource regeneration must run")
	assert(c2.endless_tier==5, "Difficulty should reach tier 5 after 3 hours, got %d"%c2.endless_tier)
	assert(float(c2.settings.interval)<base_interval)
	assert(int(c2.settings.max_buildings)>base_max_b)
	assert(bool(c2.settings.aggression), "Easy AI should become active in higher endless tiers")
	print("  final ai_b=",c2.ai.buildings.size()," ai_rec=",c2.ai.receipts.size()," tier=",c2.endless_tier," events=",r2.endless_events.size())
	assert(c2.ai.buildings.size()>=8 and c2.ai.receipts.size()>=20, "AI economy must stay active without soft-lock")
	var trees2:=0
	var ores2:=0
	var stones2:=0
	for p in sim2.tiles:
		trees2+=int(sim2.tiles[p].trees)
		if sim2.tiles[p].ore!="" and int(sim2.tiles[p].reserve)>0:ores2+=1
		stones2+=int(sim2.stone_reserves.get(p,0))
	assert(trees2>0 and ores2>0 and stones2>0)
	print("PASS 3h endless simulation: ticks=",sim2.simulation_ticks," tier=",c2.endless_tier," events=",r2.endless_events.size()," ai_buildings=",c2.ai.buildings.size()," ai_receipts=",c2.ai.receipts.size()," ms=",Time.get_ticks_msec()-now)

	# 4. Save / Load roundtrip and deterministic continuation
	assert(sim2.save_game("user://endless-menu-test.save",{"opponent":c2.state(),"menu_m7":menu.state()}))
	var loaded=Sim.new()
	assert(loaded.load_game("user://endless-menu-test.save"))
	var c_loaded=AI.new()
	assert(c_loaded.restore(loaded,loaded.saved_extras.opponent))
	assert(Endless.is_enabled(loaded))
	assert(c_loaded.endless_tier==c2.endless_tier)
	assert(c_loaded.base_settings==c2.base_settings)
	assert(c_loaded.settings==c2.settings)
	assert(Realms.state(loaded).endless_events==r2.endless_events)
	step(sim2,c2,1000)
	step(loaded,c_loaded,1000)
	assert(sim2.stock==loaded.stock)
	assert(c2.ai.stock==c_loaded.ai.stock)
	assert(c2.ai.receipts==c_loaded.ai.receipts)
	assert(Realms.state(sim2).regen_count==Realms.state(loaded).regen_count)
	assert(Realms.state(sim2).endless_events==Realms.state(loaded).endless_events)
	# Also verify menu load_game_from_menu restores mode
	menu.open_menu()
	menu.load_game_from_menu()
	assert(not menu.is_open() and menu.current_mode=="endless" and Endless.is_enabled(fixture.sim))
	print("PASS Save/Load roundtrip + deterministic continuation")
	print("ENDLESS_PASS")
	quit()
