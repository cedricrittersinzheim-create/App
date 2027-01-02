extends SceneTree
const Worker=preload("res://worker.gd")
func _initialize():call_deferred("run")
func run():
	for culture in ["alpine","highland","river"]:
		var faces:Dictionary={}
		for index in range(4):
			var a=Worker.new()
			root.add_child(a)
			a.set_appearance(index)
			a.setup(culture,Color.BROWN)
			assert(a.human!=null and a.costume==null)
			faces[a.human.key]=true
			var height:float=a.human.height_m/6.5
			var body=a.human.model.find_child("Body_LOD0",true,false) as MeshInstance3D
			assert(body.skin!=null)
			assert(height>=1.75/6.5-.0001 and height<=1.90/6.5+.0001)
			for clip in ["idle","walk","run","carry","carry_idle","chop","hammer","soldier_idle","attack"]:
				assert(a.player.has_animation(clip))
			var triangles=[]
			for level in range(3):
				a.human.set_level(level)
				var mesh=a.human.model.find_child("Body_LOD%d"%level,true,false) as MeshInstance3D
				assert(mesh.visible)
				var count=0
				for si in range(mesh.mesh.get_surface_count()):
					var arrays=mesh.mesh.surface_get_arrays(si)
					count+=arrays[Mesh.ARRAY_INDEX].size()/3
				triangles.append(count)
			assert(triangles[0]>triangles[1] and triangles[1]>triangles[2])
			a.set_lod(1)
			a.animate(Vector3.ZERO,Vector3.FORWARD,.1,1.,true)
			assert(a.cargo.is_visible_in_tree() and a.player.current_animation=="carry")
			a.animate(Vector3.ZERO,Vector3.FORWARD,.1,0.,false)
			assert(not a.cargo.visible and a.player.current_animation=="idle")
			a.set_profession("wood")
			a.working=true
			a.animate(Vector3.ZERO,Vector3.FORWARD,.1,0.,false)
			assert(a.player.current_animation=="chop")
			a.set_profession("builder")
			a.apply_costume(false,false)
			assert(a.player.current_animation=="hammer")
			a.set_profession("soldier")
			a.apply_costume(false,false)
			assert(a.player.current_animation=="attack")
			assert(a.human.model.find_child("Soldier_LOD0",true,false).visible)
			a.working=false
			a.apply_costume(false,false)
			assert(a.player.current_animation=="soldier_idle")
			a.set_lod(0)
			assert(a.human.lod==2)
			a.free()
		assert(faces.size()==4)
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.set_process(false)
	var soldier=g.make_soldier(g.world,Vector3.ZERO,false)
	assert(soldier.human!=null and soldier.profession_name=="soldier")
	var av=load("res://player_avatar.gd").new()
	root.add_child(av)
	av.setup(null,g.sim,null)
	av.build_visual()
	assert(av.actor.human!=null and av.actor.profession_name=="player")
	av.actor.running=true
	av.actor.animate(Vector3.ZERO,Vector3.FORWARD,.1,2.,false)
	assert(av.actor.player.current_animation=="run")
	av.free()
	g.free()
	print("M9_PASS 12 skinned humans, animations, three LODs, cargo, soldiers and player")
	quit()
