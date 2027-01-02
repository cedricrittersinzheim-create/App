extends Node3D
# Realistic load animal (Alpine Ox, Highland Pony, River Donkey) at real-world scale.
# Child of Worker (scale ~0.34), so local height ~0.66 -> ~0.23 world units (~1.5m shoulder).
var legs:Array[Node3D]=[]
var load_meshes:Array[MeshInstance3D]=[]
var phase:=0.
var head_pivot:Node3D

func _part(parent:Node3D,p:Vector3,s:Vector3,color:Color,kind:String="sphere",rot:=Vector3.ZERO)->MeshInstance3D:
	var n:=MeshInstance3D.new()
	if kind=="box":
		n.mesh=BoxMesh.new()
	elif kind=="cyl":
		var c:=CylinderMesh.new();c.top_radius=.5;c.bottom_radius=.5;c.height=1.;c.radial_segments=10;n.mesh=c
	else:
		var sp:=SphereMesh.new();sp.radius=.5;sp.height=1.;sp.radial_segments=12;sp.rings=7;n.mesh=sp
	n.position=p;n.scale=s;n.rotation=rot
	var m:=StandardMaterial3D.new()
	m.albedo_color=color
	m.roughness=0.86 if kind!="box" else 0.78
	m.diffuse_mode=BaseMaterial3D.DIFFUSE_BURLEY
	n.material_override=m
	parent.add_child(n)
	return n

func setup(culture:String,extra:int):
	var fur:Color={"alpine":Color("#6e5038"),"highland":Color("#5a4432"),"river":Color("#807568")}.get(culture,Color("#6e5038"))
	var dark_fur:=fur.darkened(0.22)
	var muzzle:=fur.lightened(0.18)
	var leather:=Color("#4c331e")
	var wood:=Color("#735334")
	var hoof:=Color("#2c2520")

	# Muscular barrel body + chest + hindquarters
	_part(self,Vector3(0,0.44,0.0),Vector3(0.36,0.34,0.72),fur)
	_part(self,Vector3(0,0.47,0.22),Vector3(0.34,0.36,0.34),dark_fur)
	_part(self,Vector3(0,0.44,-0.22),Vector3(0.33,0.32,0.32),fur)

	# Neck & sculpted head pivot
	head_pivot=Node3D.new();head_pivot.position=Vector3(0,0.52,0.34);add_child(head_pivot)
	_part(head_pivot,Vector3(0,0.04,0.08),Vector3(0.20,0.24,0.24),dark_fur,"sphere",Vector3(-0.35,0,0))
	_part(head_pivot,Vector3(0,0.09,0.22),Vector3(0.19,0.18,0.26),fur,"sphere",Vector3(0.22,0,0))
	_part(head_pivot,Vector3(0,0.04,0.34),Vector3(0.14,0.11,0.14),muzzle)
	for x in [-1,1]:
		if culture=="alpine":
			# Curved ox horns
			_part(head_pivot,Vector3(x*0.13,0.18,0.18),Vector3(0.036,0.18,0.036),Color("#cbb792"),"cyl",Vector3(0.25,0,-x*1.15))
		else:
			# Upright ears for highland pony / river donkey
			_part(head_pivot,Vector3(x*0.08,0.19,0.16),Vector3(0.045,0.11,0.04),dark_fur,"sphere",Vector3(-0.15,0,-x*0.25))
		_part(head_pivot,Vector3(x*0.085,0.12,0.26),Vector3(0.028,0.028,0.022),Color("#1c1714"))

	# Four realistic tapered legs with hooves
	for x in [-1,1]:
		for z in [-1,1]:
			var leg:=Node3D.new();leg.position=Vector3(x*0.125,0.34,z*0.23);add_child(leg);legs.append(leg)
			_part(leg,Vector3(0,-0.10,0),Vector3(0.075,0.22,0.082),fur,"cyl")
			_part(leg,Vector3(0,-0.25,0),Vector3(0.056,0.16,0.060),dark_fur,"cyl")
			_part(leg,Vector3(0,-0.33,0.01),Vector3(0.068,0.055,0.078),hoof,"cyl")

	# Tail with dark tuft
	_part(self,Vector3(0,0.38,-0.39),Vector3(0.032,0.24,0.032),dark_fur,"cyl",Vector3(0.22,0,0))
	_part(self,Vector3(0,0.25,-0.43),Vector3(0.052,0.09,0.052),hoof)

	# Leather girth & wooden pack-saddle frame
	_part(self,Vector3(0,0.46,-0.02),Vector3(0.39,0.36,0.10),leather,"box")
	_part(self,Vector3(0,0.62,-0.02),Vector3(0.38,0.045,0.34),wood,"box")
	for x in [-1,1]:
		_part(self,Vector3(x*0.20,0.56,-0.02),Vector3(0.04,0.18,0.32),wood.darkened(0.12),"box")

	# Pack slots (filled by real 3D wares.gd meshes)
	for i in range(extra):
		var slot:=Vector3((i-0.5*(extra-1))*0.22,0.72,-0.02)
		var crate:=_part(self,slot,Vector3(0.18,0.16,0.22),Color("#a88352"),"box")
		crate.visible=false
		load_meshes.append(crate)

func update_load(colors:Array,dt:float,speed:float,cargo:Array=[]):
	phase+=dt*speed*10.
	for i in range(legs.size()):
		legs[i].rotation.x=sin(phase+(i%2)*PI+(i/2)*PI)*0.34 if speed>0.0 else 0.0
	if head_pivot!=null:
		head_pivot.rotation.x=sin(phase*0.5)*0.05 if speed>0.0 else 0.0
	for i in range(load_meshes.size()):
		var crate:MeshInstance3D=load_meshes[i]
		var key:String=cargo[i+1].res if i+1<cargo.size() else ""
		if crate.get_meta("last_ware","")!=key:
			crate.set_meta("last_ware",key)
			var old=get_node_or_null("Pack%d"%i)
			if old:
				remove_child(old)
				old.queue_free()
			if key!="":
				var model=preload("res://wares.gd").show_item(self,key,crate.position,0.26)
				if model:model.name="Pack%d"%i
		crate.visible=i<colors.size() and not has_node("Pack%d"%i)
		if i<colors.size():crate.material_override.albedo_color=colors[i]
