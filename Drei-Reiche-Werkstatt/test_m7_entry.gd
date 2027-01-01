extends SceneTree
const Hex=preload("res://hex_grid.gd")
func _initialize():call_deferred("run")
func run():
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.set_process(false)
	var menu=game.menu_m7
	menu.open_menu()
	assert(menu.is_open() and game.current_speed==0.)
	menu.mode_buttons.skirmish.pressed.emit()
	menu.culture_choice.select(2);menu.size_choice.select(0);menu.seed_choice.value=903;menu.difficulty_choice.select(2)
	menu.start_button.pressed.emit()
	assert(not menu.is_open() and game.sim.culture=="river" and game.sim.seed_value==903 and game.rival_controller.active and game.rival_controller.difficulty=="hard")
	assert(game.job_visual!=null and game.ai_job_visual!=null and game.rival_visual!=null)
	menu.open_menu();menu.mode_buttons.campaign.pressed.emit()
	assert(menu.portrait.visible)
	menu.start_button.pressed.emit()
	assert(menu.campaign_active and not menu.campaign_complete and not game.rival_controller.active)
	assert(game.sim.culture=="alpine" and game.sim.seed_value==707)
	var s=game.sim
	var id:=-1
	game.selection="sawmill"
	for p in Hex.range_cells(s.start,7):
		if s.placement("sawmill",p,0)!="":continue
		game.rotation_index=0;game.click(p)
		if s.buildings.size()>1:id=2;break
	assert(id>0)
	game.selection="road";game.click(s.hq_flag)
	assert(not game.road_preview_to(s.buildings[id].flag).is_empty())
	game.click(s.buildings[id].flag)
	assert(s.roads.size()==1)
	for i in range(5000):
		s.tick(.1)
		if i%50==0 and menu.mission_metrics(s).complete:break
	menu.update_mission()
	assert(menu.campaign_complete and menu.mission_metrics(s).delivered==4)
	assert(game.save_current_world("user://m7-entry-campaign.save"))
	menu.campaign_complete=false
	game.load_saved_world("user://m7-entry-campaign.save")
	assert(menu.campaign_complete and menu.campaign_active and menu.mission_metrics(game.sim).complete)
	print("PASS actual main scene: menu UI starts hard skirmish, original campaign portrait, normal two-click sawmill road, actual objective, save/load")
	print("M7_ENTRY_PASS")
	quit()
