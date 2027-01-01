extends SceneTree
func _initialize():call_deferred("run")
func run():
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.open_trial()
	g.set_process(false)
	var b={"stock":{},"type":"farm","phase":0,"phase_paid":false,"done":false,"progress":0.,"rot":0}
	var counts:=[]
	for i in range(6):
		b.phase=clampi(i-1,0,3)
		b.phase_paid=i>0
		b.progress=2. if i==5 else 0.
		var parent:=Node3D.new()
		g.add_child(parent)
		g.m8_buildings.civil_site(g,parent,b,g.sim,Vector3.ZERO,Vector3(1.44,.7,1.4))
		var count=parent.get_node("SiteGeometry").get_child_count()
		assert(count not in counts)
		counts.append(count)
		parent.free()
	assert(g.sim.has_rafters(b))
	b.done=true
	assert(not g.sim.has_rafters(b))
	print("STAGES_PASS six construction states ",counts," then completion")
	g.menu_m7.front.shutdown_game()
