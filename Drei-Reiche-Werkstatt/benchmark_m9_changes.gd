extends SceneTree
func _initialize():call_deferred("run")
func run():
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.set_process(false)
	g.menu_m7.close_menu()
	g.reset_world("alpine",707,128)
	var s=g.sim
	var trees:=[]
	for p in s.tiles:
		if s.tiles[p].trees>0 and s.tiles[p].seen:trees.append(p)
	assert(not trees.is_empty())
	var initial=g.terrain_build_count
	var times:Array[float]=[]
	for i in range(500):
		var p=trees[i%trees.size()]
		var original=s.tiles[p].trees
		for amount in [0,original]:
			var start:=Time.get_ticks_usec()
			s.tiles[p].trees=amount
			s.touch_resource(p)
			s.revision+=1
			g.rebuild(false)
			times.append((Time.get_ticks_usec()-start)*.001)
		if i%10==0:await process_frame
	assert(g.terrain_build_count==initial)
	times.sort()
	print("128x128, 1000 scripted resource changes, no terrain rebuild, median ms ",times[500]," p95 ",times[949]," max ",times.back())
	quit()
