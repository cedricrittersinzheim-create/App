extends SceneTree
var root_model:Node3D
var mats={}
var wood:=Color("#633c25")
var gold:=Color("#eeb555")
var dark:=Color("#372b26")
var rock:=Color("#887969")
func block(x,y,z,w,h,d,c,angle=0.):
	var node=MeshInstance3D.new()
	node.mesh=BoxMesh.new()
	node.mesh.size=Vector3(w,h,d)
	if not mats.has(c):
		var mat=StandardMaterial3D.new()
		mat.albedo_color=c
		mats[c]=mat
	node.material_override=mats[c]
	node.position=Vector3(x,y,z)
	node.rotation.z=angle
	root_model.add_child(node)
	node.owner=root_model
func batch(wall,roof):
	var groups={}
	for node in root_model.get_children():
		var mat=node.material_override
		var c=mat.albedo_color
		var kind="Roof" if c in [roof,roof.lightened(.07)] else ("Wall" if c==wall else ("Stone" if c==rock else ("Oak_Wood" if c==wood else ("Glass" if c==dark else "Band"))))
		if not groups.has(mat):
			groups[mat]=[SurfaceTool.new(),kind]
			groups[mat][0].begin(Mesh.PRIMITIVE_TRIANGLES)
			groups[mat][0].set_material(mat)
		groups[mat][0].append_from(node.mesh,0,node.transform)
		node.free()
	for pair in groups.values():
		var obj=MeshInstance3D.new()
		obj.mesh=pair[0].commit()
		obj.name=pair[1]
		root_model.add_child(obj,true)
		obj.owner=root_model
func _initialize():
	for culture in ["river","highland","alpine"]:
		var river=culture=="river"
		var hill=culture=="highland"
		var wall=Color("#e0ac72") if river else (Color("#b09d83") if hill else Color("#e1ceac"))
		var roof=Color("#188497") if river else (Color("#b98a46") if hill else Color("#9f4031"))
		for kind in ["house","storage","port","shipyard","shrine"]:
			root_model=Node3D.new()
			root_model.name=kind
			var sea=kind in ["port","shipyard"]
			var x=-.48 if sea else 0.
			var w=1.6 if kind=="storage" else 1.12
			var h=1.4 if kind=="shrine" else (.76 if sea else 1.)
			block(0,.08,0,2.4 if sea else w+.16,.16,1.56,rock)
			block(x,.16+h/2,-.12,w,h,1.1,wall)
			for side in [-1,1]:
				for z in [-.66,-.16,.43]:
					block(x+side*w*.5,.16+h/2,z,.085,h+.05,.085,wood)
				for i in 3:
					block(x+side*(w*.5+.01),.6,-.46+i*.34,.04,.29,.19,dark)
					block(x+side*(w*.5+.03),.6,-.46+i*.34,.05,.024,.20,gold)
				block(x+side*.36,.73,.45,.17,.22,.04,dark)
				block(x+side*.36,.61,.49,.21,.045,.08,roof)
			for y in [.21,h+.14]:block(x,y,-.12,w+.11,.085,1.18,wood)
			block(x,.48,.45,.34,.65,.06,dark)
			for i in 5:block(x-.13+i*.065,.45,.488,.055,.56,.035,wood)
			for i in 3:block(x,.04+i*.06,.73-i*.083,.52,.08,.19,rock)
			for i in range(3 if river else 9):
				var u=w+.29-i*w*.116
				block(x,h+.23+i*(.09 if hill else .072),-.12,u,.10,1.35,roof.lightened(.07*(i%2)))
			if kind=="house":
				block(x-.28,h+.64,-.39,.18,.79,.19,rock)
				block(x-.28,h+1.04,-.39,.23,.09,.23,wood)
			if kind=="shrine":
				for side in [-1,1]:
					block(side*.52,.88,.62,.15,1.5,.15,rock)
					block(side*.52,1.62,.62,.21,.14,.21,gold)
				for i in 5:block(0,h+.5+i*.14,-.12,.47-i*.085,.15,.47-i*.085,gold)
			if kind in ["storage","port"]:
				for i in 6:
					var a=(.68 if sea else -.63)+(i%2)*.27
					var b=.12+int(i/2)*.21
					block(a,b+.13,.34,.25,.20,.26,wood.lightened(.16))
					block(a,b+.13,.475,.034,.20,.02,gold)
			if sea:
				for i in 10:block(.61,.18,i*.15-.68,1.08,.06,.134,wood.lightened(.18*(i%2)))
				block(.38,.93,-.53,.1,1.6,.1,wood)
				block(.73,1.64,-.53,.98,.08,.09,wood)
				block(.68,1.39,-.53,.83,.07,.09,wood,.62)
				block(1.09,1.27,-.53,.024,.73,.024,dark)
				block(1.09,.92,-.53,.085,.12,.085,gold)
				if kind=="shipyard":
					for i in 8:
						for side in [-1,1]:block(.65+side*.17,.46,i*.14-.35,.08,.58,.075,wall,-side*.54)
					block(.65,.25,.09,.13,.09,1.31,wood)
				else:
					block(.63,1.14,-.51,.45,.27,.04,roof)
			# Rear elevations are often in the foreground at the default camera angle.
			for side in [-1,1]:
				block(x+side*w*.24,h*.65,-.684,.22,.295,.042,dark)
				block(x+side*w*.24,h*.65,-.715,.028,.29,.03,wood)
				block(x+side*w*.24,h*.65,-.716,.23,.024,.03,wood)
				block(x+side*w*.24,h*.65-.16,-.71,.29,.04,.10,wood)
			if not river:
				for side in [-1,1]:
					block(x+side*w*.32,.4*h,-.69,.048,.53*h,.042,wood,side*.88)
			batch(wall,roof)
			var doc=GLTFDocument.new()
			var state=GLTFState.new()
			assert(doc.append_from_scene(root_model,state)==OK)
			assert(doc.write_to_filesystem(state,"res://assets_m8/%s/%s.glb"%[culture,kind])==OK)
			root_model.free()
	print("15 GLB")
	quit()
