extends SceneTree
const D=preload("res://delivery.gd")
func _initialize():
	call_deferred("run")
func run():
	D.start()
	var counter:=0
	var models=preload("res://m8_buildings.gd").new()
	for c in D.data:
		for k in D.data[c].buildings:
			for i in 5:
				var scene=D.fetch(c,k,false,i if i<3 else 0,i-2 if i>=3 else 0)
				assert(scene!=null)
				var node=scene.instantiate()
				assert(models.model_bounds(node).has_volume())
				node.free()
				counter+=1
				D.scenes.clear()
			if counter%25==0:await process_frame
		var seen=[]
		for k in D.data[c].roles:
			var role=D.data[c].roles[k]
			if role in seen:continue
			seen.append(role)
			for i in 3:
				var scene=D.fetch(c,k,true,i)
				assert(scene!=null)
				var node=scene.instantiate()
				root.add_child(node)
				var player=D.play(node,"Gehen")
				if role=="Soldat":print("FIGURE ",c,i," ",models.model_bounds(node)," ",player.get_animation_list() if player else [])
				assert(player and player.has_animation("Gehen") and player.has_animation("Arbeit") and player.has_animation("Stehen"))
				node.free()
				counter+=1
				D.scenes.clear()
			if counter%15==0:await process_frame
		print("TESTED ",c,counter)
	assert(counter==835)
	print("DELIVERY_PASS ",counter)
	quit()
