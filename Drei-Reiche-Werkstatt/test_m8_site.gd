extends SceneTree
func _initialize():call_deferred("run")
func run():
	var g=load("res://main.tscn").instantiate()
	root.add_child(g);await process_frame
	g.set_process(false)
	var checked:=0
	for culture in ["alpine","highland","river"]:
		g.reset_world(culture,2026,64)
		var b:Dictionary={"id":999,"type":"farm","p":g.sim.start,"rot":2,"size":Vector2i(2,2),"done":false,"phase":0,"phase_paid":true,"stock":{"wood":2,"stone":1}}
		var last_count:=0
		for phase in range(4):
			b.phase=phase
			var parent:=Node3D.new();g.objects.add_child(parent)
			var stage:Node3D=g.m8_buildings.civil_site(g,parent,b,g.sim,Vector3.ZERO,Vector3(1.44,.7,1.4))
			assert(is_equal_approx(stage.rotation.y,-2*PI/3.))
			var count:=stage.get_child_count()
			assert(count>last_count)
			var stored:=0
			for n in stage.get_children():
				if n.has_meta("physical_resource"):stored+=1
			assert(stored==3)
			last_count=count
			parent.free();checked+=1
	print("M8_SITE_PASS actual rotating 4 phases x 3 cultures=",checked," physical stock visible")
	quit()
