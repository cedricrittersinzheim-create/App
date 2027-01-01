extends SceneTree
func _initialize():call_deferred("run")
func run():
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.set_process(false)
	var l=g.landscape
	var s=g.sim
	var p:=Vector2i(31,31)
	var old=l.chunks.duplicate()
	s.tiles[p].height+=.12
	s.update_fog()
	g.rebuild(false)
	assert(l.rebuilt_chunks==4 and old[Vector2i.ZERO]==l.chunks[Vector2i.ZERO])
	var actual=l.chunks.duplicate()
	l.chunks.clear()
	g.rebuild(true)
	for key in actual:
		var a=actual[key].surface_get_arrays(0)
		var b=l.chunks[key].surface_get_arrays(0)
		for index in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_COLOR,Mesh.ARRAY_TEX_UV]:
			assert(a[index]==b[index])
	print("M9_GROUND_PASS 4 changed chunks, all surfaces equal full rebuild")
	quit()
