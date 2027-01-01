extends SceneTree
const Menu=preload("res://menu_m7.gd")
const Sim=preload("res://simulation.gd")
const Hex=preload("res://hex_grid.gd")
const AI=preload("res://ai_controller.gd")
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
	var camera_updates:=0
	var rebuilds:=0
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
	func update_camera():camera_updates+=1
	func rebuild():rebuilds+=1
	func zoom_at(_position:Vector2,scale:float):zoom=clampf(zoom*scale,8.,80.)
	func load_saved_world():
		var other=Sim.new()
		if other.load_game("user://m7-menu-test.save"):
			sim=other
			menu.restore(sim.saved_extras.get("menu_m7",{}))

func _initialize():call_deferred("run")
func run():
	var fixture:=Fixture.new();root.add_child(fixture)
	await process_frame
	var menu=Menu.new();fixture.add_child(menu);menu.setup(fixture,true);fixture.menu=menu
	assert(menu.is_open() and fixture.current_speed==0.)
	await process_frame
	var panel_rect:Rect2=menu.menu_panel.get_global_rect()
	assert(panel_rect.size.x>=540. and panel_rect.size.y>300.)
	assert(root.get_visible_rect().encloses(panel_rect))
	print("PASS M7 menu panel fits real headless viewport: ",panel_rect)
	menu.close_menu();assert(not menu.is_open() and fixture.current_speed==1.)
	menu.open_menu();menu.mode_buttons.solo.pressed.emit()
	menu.culture_choice.select(2);menu.size_choice.select(0);menu.seed_choice.value=816
	menu.start_mode()
	assert(fixture.sim.culture=="river" and fixture.sim.seed_value==816 and fixture.sim.size==64 and fixture.last_level=="" and not menu.campaign_active)
	assert(not menu.is_open() and fixture.current_speed==1.)
	print("PASS M7 solo starts actual chosen culture, seed and map size")
	menu.open_menu();menu.mode_buttons.skirmish.pressed.emit()
	menu.culture_choice.select(1);menu.size_choice.select(0);menu.seed_choice.value=902;menu.difficulty_choice.select(2)
	menu.start_mode()
	assert(fixture.sim.culture=="highland" and fixture.last_level=="hard" and fixture.rival_controller.active and fixture.rival_controller.difficulty=="hard")
	print("PASS M7 skirmish starts actual hard AI with selected culture")
	menu.minimap.refresh()
	var hidden=Vector2i(-1,-1)
	for p in fixture.sim.tiles:
		if not fixture.sim.tiles[p].seen:hidden=p;break
	assert(hidden.x>=0)
	assert(menu.minimap.map_color(hidden)==menu.minimap.hidden_color)
	var center:Vector2i=fixture.sim.start
	var pick_point:Vector2=menu.minimap.make_transform()*(Vector2(center)+Vector2(.5,.5))
	fixture.focus=Vector3(1.,0.,1.)
	assert(menu.minimap.focus_from_point(pick_point))
	var w:=Hex.world(center)
	assert(fixture.focus.is_equal_approx(Vector3(w.x,0,w.y)) and fixture.camera_updates>0)
	print("PASS M7 actual minimap hides unseen terrain, click maps to exact axial focus")
	if fixture.sim.has_method("adjust_priority"):
		menu.priority_choice.select(1)
		menu.change_priority(1)
		assert(int(fixture.sim.transport_priorities.get("boards",0))==1)
		menu.change_priority(-1)
		assert(int(fixture.sim.transport_priorities.get("boards",0))==0)
		print("PASS M7 HUD priority changes actual simulation's boards priority")
	menu.open_menu()
	menu.nature_setting.select(0);menu.nature_setting.item_selected.emit(0)
	assert(fixture.landscape.density==0 and fixture.rebuilds>0)
	menu.weather_setting.select(2);menu.weather_setting.item_selected.emit(2)
	assert(fixture.weather.mode==2)
	menu.effect_setting.button_pressed=false
	assert(not fixture.weather.effects)
	print("PASS M7 settings change real local game properties")
	menu.mode_buttons.campaign.pressed.emit();menu.start_button.pressed.emit()
	assert(menu.campaign_active and not menu.campaign_complete and fixture.sim.culture=="alpine" and fixture.sim.seed_value==707)
	var sim=fixture.sim
	assert(int(sim.stock.get("boards",0))>=4)
	var initial:Dictionary=menu.mission_metrics(sim)
	assert(not initial.complete and initial.delivered==0 and initial.produced==0)
	var id:int=build_sawmill(sim)
	assert(id>0)
	assert(not menu.mission_metrics(sim).complete)
	for i in range(5000):
		sim.tick(.1)
		if i%50==0 and menu.mission_metrics(sim).complete:break
	menu.update_mission()
	var achieved:Dictionary=menu.mission_metrics(sim)
	assert(achieved.complete and achieved.connected and achieved.produced==4 and achieved.delivered==4 and menu.campaign_complete)
	assert(sim.buildings[id].done and not sim.route(sim.buildings[id].flag,sim.hq_flag).is_empty())
	print("PASS M7 mission from real connected sawmill + production ledger + final deliveries, starting stock insufficient")
	assert(sim.save_game("user://m7-menu-test.save",{"menu_m7":menu.state()}))
	menu.campaign_complete=false
	menu.open_menu();menu.load_game_from_menu()
	assert(menu.campaign_complete and menu.campaign_active and not menu.is_open())
	assert(menu.mission_metrics(fixture.sim).complete)
	print("PASS M7 campaign state and actual economy loaded together")
	print("M7_MENU_PASS")
	quit()

func path_between(sim,a:Vector2i,b:Vector2i)->Array:
	var queue:Array=[a]
	var visited:Dictionary={a:[a]}
	while not queue.is_empty():
		var p:Vector2i=queue.pop_front()
		for d in sim.directions:
			var q:Vector2i=p+d
			if visited.has(q) or not sim.tiles.has(q) or not sim.owned(q) or absf(float(sim.tiles[q].height)-float(sim.tiles[p].height))>float(sim.build_rules.road.max_slope) or sim.tiles[q].water or sim.tiles[q].trees>0 or sim.tiles[q].ore!="" or sim.occupied.has(q) or sim.road_cells.has(q):continue
			if sim.flags.has(q) and q!=b:continue
			var path:Array=visited[p].duplicate()
			path.append(q)
			if q==b:return path
			visited[q]=path;queue.append(q)
	return []

func build_sawmill(sim)->int:
	var candidates:=Hex.range_cells(sim.start,10)
	candidates.sort_custom(func(a,b):return Hex.distance(a,sim.start)<Hex.distance(b,sim.start))
	for p in candidates:
		for rot in range(6):
			if sim.placement("sawmill",p,rot)!="":continue
			var fp:Dictionary=sim.footprint("sawmill",p,rot)
			for q in fp.cells:sim.occupied[q]=-1
			var path:=path_between(sim,sim.hq_flag,fp.flag)
			for q in fp.cells:sim.occupied.erase(q)
			if path.is_empty():continue
			var id:int=sim.place("sawmill",p,rot)
			assert(id>0 and sim.connect_road(path))
			return id
	return -1
