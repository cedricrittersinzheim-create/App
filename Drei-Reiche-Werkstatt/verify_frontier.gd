extends SceneTree
func _initialize():call_deferred("run")
func run():
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.open_trial()
	g.set_process(false)
	var s=g.sim
	var checked:=false
	for b in s.buildings.values():
		if b.type!="farm" or not b.done:continue
		assert(b.profession_tool)
		b.working=false
		g.job_visual.animate(.1)
		var worker=g.job_visual.actors[b.id].actor
		assert(g.job_visual.actors[b.id].phase=="idle" and worker.visible)
		b.working=true
		g.job_visual.animate(.1)
		assert(g.job_visual.actors[b.id].actor==worker and g.job_visual.actors[b.id].phase=="work")
		checked=true
	assert(checked)
	print("PASS idle to work")
	s.setup("alpine",2026,64)
	for p in s.cells(s.start+Vector2i(-2,-1),Vector2i(14,7)):
		s.tiles[p].trees=0;s.tiles[p].ore="";s.tiles[p].water=false;s.tiles[p].height=0.
	var tower:int=s.place("tower",s.start+Vector2i(8,1),0)
	assert(tower>0)
	var path:Array=[]
	for i in range(9):path.append(s.hq_flag+Vector2i(i,0))
	assert(s.connect_road(path))
	g.rebuild()
	var original=g.objects.get_node("TerritoryBorder").mesh.get_faces()
	for i in 3000:s.tick(.1)
	g.rebuild(false)
	var updated=g.objects.get_node("TerritoryBorder").mesh.get_faces()
	assert(s.buildings[tower].occupied and updated!=original and updated.size()==162*s.border_segments().size())
	print("PASS border stones ",original.size()/162," -> ",updated.size()/162)
	quit()
