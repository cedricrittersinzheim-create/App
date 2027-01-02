extends Node3D
# Shared CC0 human assets. Geometry, skeleton and animation clips live in each GLB.
const ROOT="res://assets_m8/humans/"
const CLOTH=preload("res://human_cloth.gdshader")
static var scenes:Dictionary={}
static var materials:Dictionary={}
static var textures:Dictionary={}
static var variants:Dictionary={}
static var counters:Dictionary={}

const EYES={"alpine":["blue","brown","grey","brown"],"highland":["green","blue","brown","grey"],"river":["brown","green","brown","brown"]}
const HEIGHTS={"alpine":[1.84,1.75,1.79,1.77],"highland":[1.88,1.76,1.80,1.75],"river":[1.86,1.78,1.81,1.75]}

var owner_worker:Node3D
var model:Node3D
var skeleton:Skeleton3D
var anim:AnimationPlayer
var meshes:Array=[]
var lod:=1
var hand_l_index:=-1
var hand_r_index:=-1
var key:=""
var height_m:=1.8
var hidden:=false
var frozen:=false
var accumulated:=0.
var current:=""
var right_grip:Node3D
var left_grip:Node3D
var chest:Node3D
var equipment_root:Node3D
var soldier_equipment:Node3D
var sword_root:Node3D
var fitted_weapon:Node3D

static func texture(name:String)->Texture2D:
	if not textures.has(name):textures[name]=load(ROOT+"textures/"+name)
	return textures[name]

static func choose(culture:String,requested:int)->int:
	if requested>=0:return posmod(requested,4)
	var n=int(counters.get(culture,0))
	counters[culture]=n+1
	return n%4

func get_material(kind:String,culture:String,index:int)->Material:
	var shared=kind=="Cloth"
	var cache_key=kind if shared else key+"/"+kind
	if materials.has(cache_key):return materials[cache_key]
	var m:Material
	if kind=="Cloth":
		var sm:=ShaderMaterial.new()
		sm.shader=CLOTH
		sm.set_shader_parameter("cloth_diff",texture("cloth_diff.jpg"))
		sm.set_shader_parameter("cloth_nor",texture("cloth_nor.png"))
		m=sm
	else:
		var st:=StandardMaterial3D.new()
		st.roughness=.62
		st.metallic_specular=.32
		match kind:
			"Skin":
				st.albedo_texture=texture(key+"_skin.jpg")
				st.normal_enabled=true
				st.normal_texture=texture("skin_nor.jpg")
				st.normal_scale=.32
				st.roughness=.66
			"Eyes":
				st.albedo_texture=texture("eye_"+str(EYES[culture][index])+".jpg")
				st.roughness=.22
			"Hair","Brows":
				st.albedo_texture=texture(key+"_hair.png" if kind=="Hair" else ("eyebrow001.png" if index in [0,2] else "eyebrow003.png"))
				st.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				st.alpha_scissor_threshold=.38
				st.cull_mode=BaseMaterial3D.CULL_DISABLED
				st.roughness=.72
		m=st
	m.resource_name=kind
	materials[cache_key]=m
	return m

func build(w:Node3D,culture:String,index:int):
	owner_worker=w
	if not HEIGHTS.has(culture):culture="alpine"
	key="%s_%d"%[culture,index]
	height_m=HEIGHTS[culture][index]
	if not scenes.has(key):scenes[key]=load(ROOT+key+".glb")
	model=scenes[key].instantiate()
	add_child(model)
	# Worker units: 0.34 world units; one world unit represents 6.5 metres.
	scale=Vector3.ONE/(6.5*.34)
	skeleton=model.find_child("Skeleton3D",true,false)
	hand_l_index=skeleton.find_bone("hand_l")
	hand_r_index=skeleton.find_bone("hand_r")
	anim=model.find_child("AnimationPlayer",true,false)
	anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for clip in anim.get_animation_list():
		anim.get_animation(clip).loop_mode=Animation.LOOP_LINEAR
	for mi in model.find_children("*","MeshInstance3D",true,false):
		var n=str(mi.name)
		var split=n.rsplit("_LOD",true,1)
		if split.size()!=2:continue
		for si in mi.mesh.get_surface_count():
			var original=mi.mesh.surface_get_material(si)
			var kind=original.resource_name if original else "Cloth"
			mi.set_surface_override_material(si,get_material(kind,culture,index))
		meshes.append({"node":mi,"group":split[0],"lod":int(split[1])})
	right_grip=make_grip("hand_r")
	left_grip=make_grip("hand_l")
	chest=BoneAttachment3D.new()
	skeleton.add_child(chest)
	chest.bone_name="spine_03"
	play("idle",0.)
	anim.seek(float(get_instance_id()%89)/89.*anim.get_animation("idle").length,true)
	refresh()
	w.arms[1].child_entered_tree.connect(_equipment_added.bind(1))
	w.arms[0].child_entered_tree.connect(_equipment_added.bind(0))
	w.torso.child_entered_tree.connect(_equipment_added.bind(2))

func make_grip(bone:String)->Node3D:
	var attachment:=BoneAttachment3D.new()
	attachment.name=bone+"_attachment"
	skeleton.add_child(attachment)
	attachment.bone_name=bone
	var grip:=Node3D.new()
	grip.name="Grip"
	attachment.add_child(grip)
	var bi=skeleton.find_bone(bone)
	var rest=skeleton.get_bone_global_rest(bi)
	grip.position=Vector3(0,.085*height_m/1.8,0)
	# Tools extend along local -Y. Point that direction forward in the rest pose.
	# Rotate about the hand's longitudinal axis to keep the grip natural.
	var side=1. if bone=="hand_l" else -1.
	var desired_y=Vector3(0,0,-1)
	var desired_x=Vector3(side,0,0)
	var z=desired_x.cross(desired_y).normalized()
	var basis=Basis(desired_x,desired_y,z).orthonormalized()
	grip.basis=rest.basis.inverse()*basis
	# Counter the human model's scale so legacy equipment retains world size.
	grip.scale=Vector3.ONE/scale.x
	return grip

func _equipment_added(node:Node,where:int):
	if node==owner_worker.cargo:return
	call_deferred("_transfer_equipment",node,where)

func _transfer_equipment(node:Node,where:int):
	if not is_instance_valid(node) or not is_instance_valid(owner_worker):return
	var parent:Node3D=owner_worker.torso if where==2 else owner_worker.arms[where]
	if node.get_parent()!=parent:return
	var item=node as Node3D
	if item==null:return
	if where==2:
		# Soldier shields and cloaks are replaced by equipment fitted to the skeleton.
		if owner_worker.profession_name=="soldier":
			item.hide()
			return
		# Preserve identifying marks, such as an opponent worker's red sash.
		parent.remove_child(item)
		chest.add_child(item)
		var bi=skeleton.find_bone("spine_03")
		var rest=skeleton.get_bone_global_rest(bi)
		item.transform=Transform3D(rest.basis.inverse().scaled(Vector3.ONE/scale.x),rest.affine_inverse()*Vector3(item.position.x*2.1,1.25*height_m/1.8,(item.position.z)*1.8))*Transform3D(Basis.IDENTITY,Vector3.ZERO)
		return
	parent.remove_child(item)
	var grip=right_grip if where==1 else left_grip
	var holder:=Node3D.new()
	holder.name="Equipment"
	grip.add_child(holder)
	holder.add_child(item)
	var offset=item.position
	if item.name=="HeldTool":
		offset=item.position
	elif owner_worker.profession_name=="soldier":
		offset=Vector3(0,-.105,.05)
	elif owner_worker.profession_name=="builder":
		offset=Vector3(0,-.19,.05)
	item.position-=offset
	# The original tools were oversized for an anatomically proportioned hand.
	holder.scale=Vector3.ONE*.48
	if where==1 and item is MeshInstance3D and owner_worker.profession_name in ["builder","soldier"]:
		item.hide()
		fit_handheld(owner_worker.profession_name)


func fit_handheld(role:String):
	if fitted_weapon!=null:return
	var attachment=right_grip.get_parent()
	fitted_weapon=Node3D.new()
	fitted_weapon.name="FittedHammer" if role=="builder" else "FittedSword"
	attachment.add_child(fitted_weapon)
	var bi=skeleton.find_bone("hand_r")
	var rest=skeleton.get_bone_global_rest(bi)
	fitted_weapon.position=Vector3(0,.085*height_m/1.8,0)
	# In the A-pose, the fist closes around an axis pointing forward.
	# Weapons extend forward; tools' length is local +Y.
	var y=Vector3(0,.15,1).normalized()
	var x=Vector3(1,0,0)
	var z=x.cross(y).normalized()
	fitted_weapon.basis=rest.basis.inverse()*Basis(x,y,z).orthonormalized()
	if role=="soldier":
		# Sword points outward and forward, extending beyond the fingers.
		var hand_dir=(skeleton.get_bone_global_rest(skeleton.find_bone("middle_01_r")).origin-rest.origin).normalized()
		y=(hand_dir*.55+Vector3(-.15,0,.85)).normalized()
		x=(Vector3(1,0,0)-y*y.x).normalized()
		z=x.cross(y).normalized()
		fitted_weapon.basis=rest.basis.inverse()*Basis(x,y,z).orthonormalized()

	var handle:=CylinderMesh.new();handle.top_radius=.017;handle.bottom_radius=.019
	handle.height=.34 if role=="builder" else .17;handle.radial_segments=10
	simple_mesh(fitted_weapon,handle,Vector3(0,.10 if role=="builder" else 0.,0),Color("#65452c"))
	if role=="builder":
		var head:=BoxMesh.new();head.size=Vector3(.045,.055,.13)
		simple_mesh(fitted_weapon,head,Vector3(0,.27,0),Color("#6f716e"),.65)
	else:
		var guard:=BoxMesh.new();guard.size=Vector3(.17,.025,.035)
		simple_mesh(fitted_weapon,guard,Vector3(0,.095,0),Color("#8c7548"),.65)
		var pommel:=SphereMesh.new();pommel.radius=.027;pommel.height=.05;pommel.radial_segments=10;pommel.rings=5
		simple_mesh(fitted_weapon,pommel,Vector3(0,-.10,0),Color("#8c7548"),.65)
		var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rings=[
			[Vector3(-.027,.11,0),Vector3(0,.11,.009),Vector3(.027,.11,0),Vector3(0,.11,-.009)],
			[Vector3(-.021,.69,0),Vector3(0,.69,.007),Vector3(.021,.69,0),Vector3(0,.69,-.007)]]
		var tip=Vector3(0,.81,0)
		for k in range(4):
			var n=(k+1)%4
			for v in [rings[0][k],rings[1][n],rings[1][k],rings[0][k],rings[0][n],rings[1][n]]:
				st.add_vertex(v)
			for v in [rings[1][k],tip,rings[1][n]]:
				st.add_vertex(v)
		st.generate_normals()
		var blade=simple_mesh(fitted_weapon,st.commit(),Vector3.ZERO,Color("#b0b3b0"),.75)
		var m=blade.material_override.duplicate()
		m.cull_mode=BaseMaterial3D.CULL_DISABLED
		blade.material_override=m

func simple_mesh(parent:Node3D,mesh:Mesh,p:Vector3,col:Color,metal:float=0.)->MeshInstance3D:
	var mi:=MeshInstance3D.new()
	mi.mesh=mesh
	mi.position=p
	var ck="equipment/"+col.to_html()+str(metal)
	if not materials.has(ck):
		var m:=StandardMaterial3D.new()
		m.albedo_color=col
		m.roughness=.42 if metal>0. else .72
		m.metallic=metal
		materials[ck]=m
	mi.material_override=materials[ck]
	parent.add_child(mi)
	return mi

func add_shield():
	if soldier_equipment!=null:return
	var attachment:=BoneAttachment3D.new()
	attachment.name="ShieldAttachment"
	skeleton.add_child(attachment)
	attachment.bone_name="lowerarm_l"
	soldier_equipment=Node3D.new()
	attachment.add_child(soldier_equipment)
	var bi=skeleton.find_bone("lowerarm_l")
	var rest=skeleton.get_bone_global_rest(bi)
	var elbow=rest.origin
	var wrist=skeleton.get_bone_global_rest(skeleton.find_bone("hand_l")).origin
	var center=elbow.lerp(wrist,.55)+Vector3(.09,0,.015)
	var desired=Basis(Vector3.FORWARD,PI/2.) # cylinder axis Y -> outward X
	desired=Basis(Vector3(0,0,1),-PI/2.)
	soldier_equipment.transform=Transform3D(rest.basis.inverse()*desired,rest.affine_inverse()*center)
	var wood:=CylinderMesh.new();wood.top_radius=.28;wood.bottom_radius=.28;wood.height=.035;wood.radial_segments=24
	var enemy:bool=owner_worker.tunic_color.r>.48 and owner_worker.tunic_color.g<.32 and owner_worker.tunic_color.b<.32
	var colors={"alpine":Color("#465d3c"),"highland":Color("#3c5070"),"river":Color("#3d7771")}
	var col:Color=Color("#8d3d32") if enemy else colors.get(owner_worker.culture_name,Color("#465d3c"))
	simple_mesh(soldier_equipment,wood,Vector3.ZERO,col)
	var rim:=TorusMesh.new();rim.inner_radius=.255;rim.outer_radius=.29;rim.rings=24;rim.ring_segments=6
	simple_mesh(soldier_equipment,rim,Vector3.ZERO,Color("#62503c"))
	var boss:=SphereMesh.new();boss.radius=.075;boss.height=.09;boss.radial_segments=12;boss.rings=6
	simple_mesh(soldier_equipment,boss,Vector3(0,.025,0),Color("#77766d"),.7)

func refresh():
	if owner_worker==null:return
	var role:String=owner_worker.profession_name
	if role=="soldier":add_shield()
	if soldier_equipment:soldier_equipment.visible=role=="soldier" and not hidden
	for entry in meshes:
		var show=not hidden and int(entry.lod)==lod
		match str(entry.group):
			"Body":pass
			"CivilianHat":show=show and role!="soldier"
			"Builder":show=show and role in ["builder","wood","quarry"]
			"Soldier":show=show and role=="soldier"
			"Player":show=show and role=="player"
		var mi:MeshInstance3D=entry.node
		if mi.visible!=show:mi.visible=show
		mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if int(entry.lod)==2 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON

func set_level(level:int):
	level=clampi(level,0,2)
	if level==lod:return
	lod=level
	refresh()

func play(clip:String,blend:float=.15):
	if anim==null or frozen:return
	if current==clip and anim.is_playing():return
	var old=current
	current=clip
	anim.play(clip,blend)
	if old=="":anim.advance(0.)
	# Preserve gait phase when alternating between carrying and empty walking.
	if old in ["walk","carry"] and clip in ["walk","carry"]:
		var previous=anim.get_animation(old)
		var fraction=fposmod(anim.current_animation_position,maxf(.001,previous.length))/maxf(.001,previous.length)
		if fraction>0.:anim.seek(fraction*anim.get_animation(clip).length,false)

func choose_clip(moving:bool,loaded:bool)->String:
	var role:String=owner_worker.profession_name
	if moving:
		if loaded:return "carry"
		if owner_worker.running:return "run"
		return "walk"
	if loaded:return "carry_idle"
	if role=="soldier":return "attack" if owner_worker.working else "soldier_idle"
	if owner_worker.working:
		if role in ["wood","quarry","forester"]:return "chop"
		return "hammer"
	return "idle"

func drive(moving:bool,loaded:bool,speed:float,dt:float):
	if frozen:return
	var clip=choose_clip(moving,loaded)
	play(clip)
	if moving:
		if clip=="run":anim.speed_scale=1.15 if owner_worker.running else 1.
		else:anim.speed_scale=clampf(speed*(.85 if loaded else 1.),.65,1.65) if owner_worker.profession_name!="player" else 1.05
	else:
		anim.speed_scale=1.

func tick(dt:float):
	if frozen or hidden or anim==null:return
	accumulated+=dt
	var interval=0. if lod==0 else (.045 if lod==1 else .12)
	if accumulated+.00001>=interval:
		anim.advance(accumulated)
		accumulated=0.

func review(clip:String,fraction:float):
	frozen=false
	anim.stop()
	current=clip
	anim.speed_scale=1.
	anim.play(clip,0.)
	anim.advance(0.)
	anim.seek(clampf(fraction,0.,1.)*anim.get_animation(clip).length,true)
	frozen=true

func hand_midpoint()->Vector3:
	var a=skeleton.get_bone_global_pose(hand_l_index)
	var b=skeleton.get_bone_global_pose(hand_r_index)
	var pa=a*Vector3(0,.06,0)
	var pb=b*Vector3(0,.06,0)
	return ((pa+pb)*.5)*scale.x
