extends SceneTree
func _initialize():call_deferred("run")
func run():
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.set_process(false)
	var s=g.sim
	var start:Vector2i=s.hq_flag
	var mid:Vector2i
	var end:Vector2i
	var found:=false
	for d in preload("res://hex_grid.gd").DIRS:
		var ok:=true
		for i in range(1,5):
			var p:Vector2i=start+d*i
			if (i%2==0 and s.flag_reason(p)!="") or s.tiles[p].water or s.tiles[p].trees>0 or s.occupied.has(p) or s.tiles[p].ore!="" or absf(s.tiles[p].height-s.tiles[p-d].height)>s.build_rules.road.max_slope:ok=false
		if ok:
			mid=start+2*d
			end=start+4*d
			found=true
			break
	assert(found)
	g.selection="flag"
	g.click(mid)
	g.click(end)
	g.selection="road"
	g.click(mid)
	g.click(end)
	assert(s.roads.size()==1)
	var r=s.roads[0]
	assert(r.approach.is_empty())
	for i in range(10):s.tick(.1)
	assert(r.walked==0)
	g.rebuild(false)
	g.update_weather(0.)
	assert(g.flags_visual.back().get_meta("signal_id")==1)
	g.click(start)
	g.click(mid)
	assert(r.approach.size()>=4 and r.approach.back()==mid)
	g.rebuild(false)
	g.update_weather(0.)
	assert(g.flags_visual.back().get_meta("signal_id")==0)
	s.reserved[end]=s.flag_capacity()
	g.update_weather(0.)
	assert(g.flags_visual.back().get_meta("signal_id")==2)
	print("M10_FLAGS_PASS disconnected, linked, full, HQ route")
	quit()
