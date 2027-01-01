extends Node3D
# Original stylized load animal using articulated primitive geometry; one per allocated team.
var legs:Array[Node3D]=[]
var load_meshes:Array[MeshInstance3D]=[]
var phase:=0.
func part(parent:Node3D,loc:Vector3,scale_v:Vector3,col:Color,round_shape:=true)->MeshInstance3D:
	var m:=MeshInstance3D.new()
	if round_shape:
		var mesh:=SphereMesh.new();mesh.radius=.5;mesh.height=1.;mesh.radial_segments=12;mesh.rings=6;m.mesh=mesh
	else:m.mesh=BoxMesh.new()
	var material:=StandardMaterial3D.new();material.albedo_color=col;material.roughness=.9;m.material_override=material
	m.position=loc;m.scale=scale_v;parent.add_child(m);return m
func setup(culture:String,extra:int):
	var fur:Color={"alpine":Color("#896548"),"highland":Color("#80705c"),"river":Color("#a48460")}[culture]
	var muzzle:=fur.lightened(.23)
	part(self,Vector3(0,.27,0),Vector3(.34,.36,.63),fur)
	part(self,Vector3(0,.31,.26),Vector3(.21,.30,.21),fur)
	part(self,Vector3(0,.40,.37),Vector3(.24,.22,.31),fur)
	part(self,Vector3(0,.34,.50),Vector3(.21,.12,.17),muzzle)
	for x in [-1,1]:
		var horn:=part(self,Vector3(x*.14,.48,.33),Vector3(.19,.035,.035),Color("#e0cba3"))
		horn.rotation.z=x*.33
		part(self,Vector3(x*.12,.43,.42),Vector3(.035,.035,.025),Color("#32261f"))
		part(self,Vector3(x*.14,.43,.28),Vector3(.10,.06,.10),fur)
		for z in [-1,1]:
			var leg:=Node3D.new();leg.position=Vector3(x*.115,.19,z*.20);add_child(leg);legs.append(leg)
			part(leg,Vector3(0,-.08,0),Vector3(.055,.20,.062),fur)
			part(leg,Vector3(0,-.16,.01),Vector3(.079,.065,.09),Color("#443526"))
	part(self,Vector3(0,.25,-.36),Vector3(.036,.16,.04),fur)
	part(self,Vector3(0,.43,-.04),Vector3(.39,.045,.36),Color("#76532e"),false)
	part(self,Vector3(0,.34,-.03),Vector3(.39,.05,.08),Color("#3c3528"),false)
	for i in range(extra):
		var crate:=part(self,Vector3((i-.5*(extra-1))*.17,.53,-.045),Vector3(.16,.15,.23),Color("#c39053"),false)
		crate.visible=false;load_meshes.append(crate)
func update_load(colors:Array,dt:float,speed:float,cargo:Array=[]):
	phase+=dt*speed*10.
	for i in range(legs.size()):legs[i].rotation.x=sin(phase+(i%2)*PI+(i/2)*PI)*.40 if speed>0 else 0.
	for i in range(load_meshes.size()):
		var crate:MeshInstance3D=load_meshes[i]
		var key:String=cargo[i+1].res if i+1<cargo.size() else ""
		if crate.get_meta("last_ware","")!=key:
			crate.set_meta("last_ware",key)
			var old=get_node_or_null("Pack%d"%i)
			if old:
				remove_child(old)
				old.queue_free()
			var model=preload("res://wares.gd").show_item(self,key,crate.position,.17)
			if model:model.name="Pack%d"%i
		crate.visible=i<colors.size() and not has_node("Pack%d"%i)
		if i<colors.size():load_meshes[i].material_override.albedo_color=colors[i]
