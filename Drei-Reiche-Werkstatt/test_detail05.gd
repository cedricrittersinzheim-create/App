extends SceneTree
const Hex=preload("res://hex_grid.gd")
func _initialize():call_deferred("run")
func run():
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.set_process(false)
	var s=g.sim
	var placed:Array=[]
	for type in ["sawmill","mill","bakery"]:
		var id:int=-1
		for p in s.tiles:
			if Hex.distance(p,s.start)>8:continue
			if s.placement(type,p,0)=="":
				id=s.place(type,p,0)
				break
		assert(id>0)
		s.buildings[id].done=true
		placed.append(id)
	g.rebuild()
	var built:Dictionary={}
	for node in g.objects.get_children():
		if node.has_meta("building_type"):
			built[node.get_meta("building_type")]=true
	for type in ["hq","sawmill","mill","bakery"]:assert(built.has(type))
	assert(g.mill_visuals.has(placed[1]))
	var rotor=g.mill_visuals[placed[1]]
	var angle:Basis=rotor.basis
	rotor._process(.5)
	assert(not rotor.basis.is_equal_approx(angle))
	var angle2:Basis=rotor.basis
	g.rebuild()
	rotor=g.mill_visuals[placed[1]]
	assert(rotor.basis.is_equal_approx(angle2))
	g.weather.effects=false
	g.update_weather(0.)
	angle=rotor.basis
	rotor._process(.5)
	assert(rotor.basis.is_equal_approx(angle))
	print("DETAIL05_PASS: all four native imported buildings, animated rotor, rebuild phase preservation and effects toggle")
	quit()
