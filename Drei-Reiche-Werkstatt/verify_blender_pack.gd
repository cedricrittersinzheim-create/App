extends SceneTree
const Pack=preload("res://werkstatt.gd")
func _initialize():call_deferred("run")
func run():
	Pack.ROOT="res://abnahme/blender/"
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.set_process(false)
	g.reset_world("alpine",2026,64)
	var model=g.m8_buildings.instantiate(g,g.world,{"type":"well","id":-1,"rot":0},g.sim,Vector3.ZERO,Vector3.ONE)
	assert(model.get_meta("asset_path").begins_with("pack/"))
	var part=model.find_children("*","MeshInstance3D",true,false)[0]
	var mat=part.get_active_material(0)
	assert(mat.albedo_texture and mat.normal_texture and mat.roughness_texture and mat.metallic_texture and mat.ao_texture)
	print("BLENDER_GODOT_PASS ",mat.get_class()," albedo, normal, roughness, metallic, AO")
	g.menu_m7.front.shutdown_game()
