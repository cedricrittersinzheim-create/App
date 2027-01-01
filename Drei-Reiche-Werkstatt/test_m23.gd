extends SceneTree
func _initialize():call_deferred("run")
func run():
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.set_process(false)
	var m=g.menu_m7
	for index in range(m.chapters.size()):
		m.open_menu()
		m.chapter_choice.select(index)
		m.start_mode("campaign")
		var s=g.sim
		var plan=preload("res://ai_controller.gd").new()
		plan.ai=s
		assert(not m.mission_metrics(s).complete)
		assert(plan.try_build(m.campaign.objective.building))
		for i in range(6000):
			s.tick(.1)
			if i%50==0 and m.mission_metrics(s).complete:break
		m.update_mission()
		print("Chapter ",index," ",m.campaign_status)
		assert(m.campaign_complete)
		assert(g.save_current_world("user://m23-check.save"))
		g.load_saved_world("user://m23-check.save")
		assert(m.campaign_complete and m.active_chapter==index)
		m.advance_chapter()
	print("M23_PASS")
	quit()
