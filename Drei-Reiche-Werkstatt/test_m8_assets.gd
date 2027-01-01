extends SceneTree
const Models=preload("res://m8_buildings.gd")
func _initialize():call_deferred("run")
func run():
	var catalogue:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://catalogue.json"))
	var m=Models.new()
	var hashes:Dictionary={}
	var total:=0
	var mesh_nodes:=0
	var tris:=0
	var max_nodes:=0
	var max_tris:=0
	var lod_count:=0
	var offsets:=0
	for culture in catalogue:
		for type in catalogue[culture]:
			var d:Dictionary=catalogue[culture][type]
			if not d.enabled and type!="hq":continue
			var path:="res://assets_m8/%s/%s.glb"%[culture,type]
			assert(ResourceLoader.exists(path),"Missing active asset "+path)
			var sha:=FileAccess.get_sha256(path)
			assert(not hashes.has(sha),"Shared exact GLB "+path)
			var contract=m.contract("building/"+culture+"/"+type)
			assert(contract.sha256==sha)
			hashes[sha]=path
			var scene=load(path)
			assert(scene is PackedScene)
			var node:Node3D=scene.instantiate()
			var bounds:AABB=m.model_bounds(node)
			assert(bounds.size.x>.3 and bounds.size.y>.3 and bounds.size.z>.3,"Degenerate "+path)
			if absf(bounds.position.y)>.01 or Vector2(bounds.get_center().x,bounds.get_center().z).length()>.01:offsets+=1
			var has_lod=false
			var stack:Array=[node]
			var nodes:=0
			var faces:=0
			while not stack.is_empty():
				var n:Node=stack.pop_back()
				if n is MeshInstance3D and n.mesh!=null:
					nodes+=1
					if n.mesh is ArrayMesh:
						for surf in n.mesh.get_surface_count():
							var surface=RenderingServer.mesh_get_surface(n.mesh.get_rid(),surf)
							if not surface.get("lods",[]).is_empty():has_lod=true
					faces+=n.mesh.get_faces().size()/3
				for child in n.get_children():stack.append(child)
			assert(nodes>0 and faces>=40,"Insufficient geometry "+path)
			if has_lod:lod_count+=1
			else:
				assert(faces<=int(contract.lod1_target))
				print("Below LOD1 budget without reduction ",path," ",faces)
			
			assert(faces==int(contract.triangles) and faces<=int(contract.triangle_limit))
			mesh_nodes+=nodes;tris+=faces;max_nodes=maxi(max_nodes,nodes);max_tris=maxi(max_tris,faces)
			node.free();total+=1
	assert(offsets==0)
	assert(total==115,"Catalogue coverage changed: "+str(total))
	print("Imported LOD ",lod_count," pivot offsets ",offsets)
	print("M8_ASSETS_PASS active=",total," unique_sha=",hashes.size()," actual_nodes_total=",mesh_nodes," tris_total=",tris," max_nodes=",max_nodes," max_tris=",max_tris)
	quit()
