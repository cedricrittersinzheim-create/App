extends SceneTree
const Hex=preload("res://hex_grid.gd")
func _initialize():call_deferred("run")
func run():
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.set_process(false)
	print("M8_NATURE_BENCH Linux Godot headless; no draw/GPU timing; artificial revealed regions")
	for size in [64,128]:
		g.reset_world("alpine",2026,size)
		var count:=0
		for p in g.sim.tiles:
			g.sim.tiles[p].seen=Hex.distance(p,g.sim.start)<=28
			if g.sim.tiles[p].seen:count+=1
		for density in [0,1]:
			g.landscape.density=density
			var start:=Time.get_ticks_msec()
			g.rebuild()
			var rebuild_ms:=Time.get_ticks_msec()-start
			var tris:=0
			var instances:=0
			for b in g.landscape.nature_batches:
				tris+=int(b.mesh.get_faces().size()/3)*b.poses.size()
				instances+=b.poses.size()
			print("map ",size," revealed=",count," density=",density," chunks=",g.landscape.nature_batches.size()," inst=",instances," nature_tri=",tris," rebuild_ms=",rebuild_ms)
	quit()
