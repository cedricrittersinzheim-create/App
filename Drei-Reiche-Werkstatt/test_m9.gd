extends SceneTree
const Worker=preload("res://worker.gd")
class NativeWorker extends "res://worker.gd":
	func apply_costume(_moving:bool,_loaded:bool)->bool:return false
func _initialize():call_deferred("run")
func run():
	for culture in ["alpine","highland","river"]:
		var imported=Worker.new()
		root.add_child(imported)
		imported.setup(culture,Color.BROWN)
		imported.animate(Vector3.ZERO,Vector3.FORWARD,.1,1.,true)
		assert(imported.costume and imported.player and imported.cargo.visible)
		imported.free()
		var a=NativeWorker.new()
		root.add_child(a)
		a.setup(culture,Color.BROWN)
		for loaded in [true,false]:
			for i in range(13):
				a.phase=i*TAU/12.
				a.animate(Vector3.ZERO,Vector3.FORWARD,0.,1. if i<12 else 0.,loaded)
				assert(a.using_proxy and a.proxy.visible and a.proxy.mesh.get_surface_count()==1)
				assert(a.cargo.is_visible_in_tree()==loaded)
				assert(a.proxy.mesh.get_aabb().size.y>.6)
				for part in a.body_parts:assert(not part.visible)
		a.set_lod(1)
		assert(not a.proxy.visible)
		for part in a.body_parts:assert(part.visible)
		a.set_lod(-1)
		a.set_detail(false)
		a.animate(Vector3.ZERO,Vector3.FORWARD,.1,1.,true)
		a.set_profession("wood")
		assert(not a.using_proxy)
		a.free()
	assert(Worker.poses.size()==78)
	print("M9_PASS 78 poses, cargo, LOD and profession")
	quit()
