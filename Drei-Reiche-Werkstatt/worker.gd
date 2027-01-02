extends Node3D
const Delivery=preload("res://delivery.gd")
const Pack=preload("res://werkstatt.gd")
const HumanVisual=preload("res://human_visual.gd")
var human:Node3D
var appearance:=-1
var running:=false
static var legacy_for_tests:=false

func set_appearance(index:int):
	appearance=posmod(index,4)

func rebuild_appearance(index:int):
	if human==null:return
	appearance=posmod(index,4)
	var c=culture_name if culture_name in ["alpine","highland","river"] else "alpine"
	var old=human
	arms[1].child_entered_tree.disconnect(old._equipment_added.bind(1))
	arms[0].child_entered_tree.disconnect(old._equipment_added.bind(0))
	torso.child_entered_tree.disconnect(old._equipment_added.bind(2))
	human=HumanVisual.new()
	human.name="HumanVisualNext"
	add_child(human)
	human.build(self,c,appearance)
	for pair in [[old.right_grip,human.right_grip],[old.left_grip,human.left_grip]]:
		for child in pair[0].get_children():
			pair[0].remove_child(child)
			pair[1].add_child(child)
	if old.fitted_weapon!=null:
		var weapon=old.fitted_weapon
		weapon.get_parent().remove_child(weapon)
		human.right_grip.get_parent().add_child(weapon)
		human.fitted_weapon=weapon
	remove_child(old)
	old.queue_free()
	human.name="HumanVisual"
	player=human.anim
	human.refresh()
	human.drive(last_moving,last_loaded,human_speed,0.)
	update_lod()

func appearance_label()->String:
	if human==null:return ""
	var i=int(human.key.get_slice("_",1))
	var labels={"alpine":["Mann, jung","Frau, jung","Mann, älter","Frau, mittleren Alters"],"highland":["Mann, mittleren Alters","Frau, jung","Mann, älter","Frau, älter"],"river":["Mann, jung","Frau, mittleren Alters","Mann, älter","Frau, jung"]}
	var c:String=human.key.get_slice("_",0)
	return labels[c][i]+" · %.2f m"%human.height_m

func hide_human():
	if human:
		human.hidden=true
		human.refresh()
	hips.hide()

func review_action(name:String,t:float):
	if human:human.review(name,t)

func review_builder_tool():
	pass

# Skinned human figures. All poses remain driven by callers' real sim state.
# Compatible public joints: hips, torso, legs, arms, cargo, setup(), sculpt(), animate().
var hips:Node3D
var torso:Node3D
var legs:Array[Node3D]=[]
var shins:Array[Node3D]=[]
var feet:Array[Node3D]=[]
var arms:Array[Node3D]=[]
var forearms:Array[Node3D]=[]
var cargo:Node3D
var phase:float=0.
var initialized:=false
var detail_parts:Array[MeshInstance3D]=[]
var near_detail:=false
var lod_override:=-1 # -1 automatic, 0 low detail, 1 high detail
var culture_name:="alpine"
var profession_name:=""
var tunic_color:=Color("#a77c51")
var detail_clock:=0.0
static var shared_meshes:Dictionary={}
static var shared_materials:Dictionary={}

func shared_shape(kind:String)->Mesh:
	if shared_meshes.has(kind):return shared_meshes[kind]
	var mesh:Mesh
	if kind=="box":
		mesh=BoxMesh.new()
	elif kind=="cylinder":
		var cyl:=CylinderMesh.new();cyl.top_radius=.5;cyl.bottom_radius=.5;cyl.height=1.;cyl.radial_segments=16;cyl.rings=2;mesh=cyl
	else:
		var sphere:=SphereMesh.new();sphere.radius=.5;sphere.height=1.;sphere.radial_segments=18;sphere.rings=10;mesh=sphere
	shared_meshes[kind]=mesh
	return mesh

func material(color:Color)->StandardMaterial3D:
	var key:=color.to_html(true)
	if shared_materials.has(key):return shared_materials[key]
	var m:=StandardMaterial3D.new();m.albedo_color=color.darkened(.08);m.roughness=.86;m.metallic_specular=.26;m.diffuse_mode=BaseMaterial3D.DIFFUSE_BURLEY;m.rim_enabled=false
	shared_materials[key]=m
	return m

func part(parent:Node3D,p:Vector3,s:Vector3,color:Color,kind:String="sphere",detail:bool=false)->MeshInstance3D:
	var obj:=MeshInstance3D.new()
	obj.scale=s;obj.position=p;parent.add_child(obj)
	if detail:
		detail_parts.append(obj);obj.visible=near_detail
		obj.set_meta("part_kind",kind);obj.set_meta("part_color",color)
		if near_detail:assign_part(obj,kind,color)
	else:
		assign_part(obj,kind,color)
		if cargo==null:body_parts.append(obj)
	return obj

func assign_part(obj:MeshInstance3D,kind:String,color:Color):
	obj.mesh=shared_shape(kind);obj.material_override=material(color)

func sculpt(parent:Node3D,p:Vector3,s:Vector3,color:Color,round_shape:=true):
	var obj:=part(parent,p,s,color,"sphere" if round_shape else "box")
	# Cargo colors are modified by callers; don't share those materials.
	obj.material_override=obj.material_override.duplicate()
	return obj

func setup(culture:String,color:Color):
	if legacy_for_tests:
		setup_legacy(culture,color)
		return
	scale=Vector3.ONE*.34
	culture_name=culture;tunic_color=color
	# Lightweight compatibility anchors preserve existing cargo and tool callers.
	hips=Node3D.new();hips.position.y=.40;add_child(hips)
	torso=Node3D.new();hips.add_child(torso)
	for side in [-1,1]:
		var leg:=Node3D.new();hips.add_child(leg);leg.position=Vector3(side*.056,0,0);legs.append(leg)
		var shin:=Node3D.new();leg.add_child(shin);shin.position=Vector3(0,-.19,0);shins.append(shin)
		var foot:=Node3D.new();shin.add_child(foot);foot.position=Vector3(0,-.185,0);feet.append(foot)
		var arm:=Node3D.new();torso.add_child(arm);arm.position=Vector3(side*.128,.255,0);arms.append(arm)
		var forearm:=Node3D.new();arm.add_child(forearm);forearm.position=Vector3(0,-.15,0);forearms.append(forearm)
	cargo=Node3D.new();cargo.position=Vector3(0,.14,.20);torso.add_child(cargo)
	sculpt(cargo,Vector3.ZERO,Vector3(.13,.10,.11),Color("#8c704b"),false)
	sculpt(cargo,Vector3(0,0,.057),Vector3(.132,.018,.012),Color("#4b3524"),false)
	cargo.visible=false
	var c=culture if culture in ["alpine","highland","river"] else "alpine"
	human=HumanVisual.new()
	human.name="HumanVisual"
	add_child(human)
	human.build(self,c,HumanVisual.choose(c,appearance))
	player=human.anim
	lod_initialized=true
	set_process(true)
	update_lod()

var lod_initialized:=false

func setup_legacy(culture:String,color:Color):
	# Real-world scale: figure local height ~0.90 * 0.34 = 0.306 world units (~1.9m human next to 6-8m cottages).
	scale=Vector3.ONE*0.34
	culture_name=culture;tunic_color=color
	var skin:=Color("#d8b38c") if culture!="river" else Color("#c8a27c")
	var shadow_skin:=skin.darkened(.16)
	var cloth:Color={"alpine":Color("#5a534a"),"highland":Color("#4f4b56"),"river":Color("#7b7162")}.get(culture,Color("#5c554c"))
	var shoes:=Color("#3d2f22")
	var hide:=Color("#5e4229")
	var tunic:Color=color.lerp({"alpine":Color("#485c3a"),"highland":Color("#4a526e"),"river":Color("#9b8668")}.get(culture,color),0.45)
	var accent:Color={"alpine":Color("#3c5c38"),"highland":Color("#454c78"),"river":Color("#397370")}.get(culture,Color("#486848"))

	hips=Node3D.new();hips.position.y=.40;add_child(hips)
	torso=Node3D.new();hips.add_child(torso)
	# Adult human torso (tapered waist, natural shoulders, belted tunic)
	part(torso,Vector3(0,.16,0),Vector3(.21,.29,.13),tunic,"cylinder")
	part(torso,Vector3(0,.02,0),Vector3(.22,.11,.14),tunic.darkened(.08),"cylinder")
	part(torso,Vector3(0,.06,0),Vector3(.225,.038,.145),hide,"box")
	part(torso,Vector3(0,.06,.076),Vector3(.042,.032,.014),Color("#b89c56"),"box",true)
	part(torso,Vector3(0,.20,.068),Vector3(.036,.13,.016),accent.darkened(.18),"box",true)
	# Leather shoulder strap & belt pouch
	var sash:=part(torso,Vector3(0,.16,.074),Vector3(.036,.24,.018),hide,"box",true)
	sash.rotation.z=-.58
	part(torso,Vector3(-.105,.05,.032),Vector3(.062,.082,.078),hide,"box",true)

	# Adult head & neck (~1:7 head-to-body ratio, not a bobblehead)
	part(torso,Vector3(0,.315,0),Vector3(.068,.072,.068),shadow_skin,"cylinder")
	part(torso,Vector3(0,.395,0),Vector3(.118,.142,.122),skin,"sphere")
	part(torso,Vector3(0,.355,.022),Vector3(.086,.048,.084),skin,"sphere",true)
	# Hair back & brows
	part(torso,Vector3(0,.412,-.024),Vector3(.122,.112,.108),Color("#4a3624"),"sphere")
	for side in [-1,1]:
		part(torso,Vector3(side*.026,.408,.056),Vector3(.018,.014,.012),Color("#2b2119"),"sphere",true)

	# Culture-distinct medieval headwear & garment details
	if culture=="alpine":
		part(torso,Vector3(0,.462,-.005),Vector3(.18,.024,.175),Color("#4b5036"),"cylinder")
		part(torso,Vector3(0,.492,-.008),Vector3(.125,.068,.125),Color("#52583b"),"sphere")
		part(torso,Vector3(0,.470,-.006),Vector3(.132,.018,.130),hide,"cylinder",true)
		var feather:=part(torso,Vector3(.068,.512,-.008),Vector3(.014,.082,.012),Color("#d9c698"),"box",true);feather.rotation.z=-.38
	elif culture=="highland":
		part(torso,Vector3(0,.478,-.006),Vector3(.175,.062,.170),accent.darkened(.14),"sphere")
		part(torso,Vector3(0,.456,0),Vector3(.145,.020,.145),Color("#282c3e"),"cylinder")
		# Pleated wool kilt & sporran
		part(hips,Vector3(0,-.055,0),Vector3(.235,.175,.165),Color("#494860"),"cylinder")
		for x in [-.065,0.,.065]:part(hips,Vector3(x,-.055,.084),Vector3(.014,.16,.012),Color("#a88e64"),"box",true)
		part(hips,Vector3(0,-.01,.090),Vector3(.058,.062,.032),hide,"sphere",true)
	else:
		# River realm wide-brimmed sun/travel hat & vest
		part(torso,Vector3(0,.458,-.006),Vector3(.21,.022,.205),Color("#9e865e"),"cylinder")
		part(torso,Vector3(0,.482,-.006),Vector3(.13,.058,.128),Color("#b8a37e"),"sphere")
		part(torso,Vector3(0,.464,-.006),Vector3(.138,.020,.136),accent,"cylinder",true)

	# Articulated adult legs (thigh + shin + boot touching y=0) & arms
	for side in [-1,1]:
		var leg:=Node3D.new();hips.add_child(leg);leg.position=Vector3(side*.056,0,0);legs.append(leg)
		part(leg,Vector3(0,-.095,0),Vector3(.076,.20,.080),cloth,"cylinder")
		var shin:=Node3D.new();leg.add_child(shin);shin.position=Vector3(0,-.19,0);shins.append(shin)
		part(shin,Vector3(0,-.090,0),Vector3(.064,.19,.068),cloth.darkened(.14),"cylinder")
		var foot:=Node3D.new();shin.add_child(foot);foot.position=Vector3(0,-.185,0);feet.append(foot)
		part(foot,Vector3(0,-.015,.022),Vector3(.072,.048,.125),shoes,"box")

		var arm:=Node3D.new();torso.add_child(arm);arm.position=Vector3(side*.128,.255,0);arms.append(arm)
		part(arm,Vector3(0,-.075,0),Vector3(.068,.165,.070),accent,"cylinder")
		var forearm:=Node3D.new();arm.add_child(forearm);forearm.position=Vector3(0,-.15,0);forearms.append(forearm)
		part(forearm,Vector3(0,-.065,0),Vector3(.056,.135,.058),accent.darkened(.08),"cylinder")
		part(forearm,Vector3(0,-.135,.012),Vector3(.052,.058,.052),skin,"sphere")

	cargo=Node3D.new();cargo.position=Vector3(0,.14,.16);torso.add_child(cargo)
	sculpt(cargo,Vector3.ZERO,Vector3(.16,.14,.14),Color("#bc995e"),false)
	sculpt(cargo,Vector3(0,0,.072),Vector3(.15,.026,.01),shoes,false)
	cargo.visible=false
	set_process(true)
	update_lod()

func set_profession(role:String):
	if profession_name==role:return
	profession_name=role
	if human:
		human.refresh()
		if not last_moving:human.drive(false,last_loaded,0.,0.)
		return
	apply_costume(false,false)
	if using_proxy:show_body(true)
	var leather:=Color("#5a4030")
	# Useful role silhouette: leather bib for stone, strapped logworker vest,
	# rolled planting pouch for forest. Tools remain caller-provided and real.
	match role:
		"wood":
			part(torso,Vector3(0,.18,.10),Vector3(.19,.215,.035),Color("#ae835a"),"box")
			for side in [-1,1]:
				var strap:=part(torso,Vector3(side*.073,.20,.125),Vector3(.022,.22,.024),leather,"box",true);strap.rotation.z=side*.09
			part(torso,Vector3(-.119,.081,-.04),Vector3(.093,.084,.071),leather,"box")
		"quarry":
			part(torso,Vector3(0,.125,.11),Vector3(.205,.252,.035),Color("#9c917c"),"box")
			part(torso,Vector3(0,.025,.127),Vector3(.185,.034,.023),leather,"box",true)
			part(torso,Vector3(.121,.073,-.04),Vector3(.095,.104,.082),leather,"box")
		"forester":
			part(torso,Vector3(0,.18,.10),Vector3(.20,.194,.029),Color("#6f8055"),"box")
			part(torso,Vector3(-.11,.07,-.09),Vector3(.119,.135,.124),Color("#b39764"),"box")
			part(torso,Vector3(-.11,.112,-.154),Vector3(.118,.055,.025),leather,"box",true)
		_:pass

func set_detail(high:bool):
	if near_detail==high:return
	near_detail=high
	if proxy!=null and high:show_body(true)
	for mesh in detail_parts:
		if is_instance_valid(mesh):
			if high and mesh.mesh==null:assign_part(mesh,str(mesh.get_meta("part_kind")),mesh.get_meta("part_color"))
			mesh.visible=high

func set_lod(mode:int):
	lod_override=clampi(mode,-1,1)
	if using_proxy and mode>=0:show_body(true)
	update_lod()

func update_lod():
	if human:
		if lod_override>=0:
			human.set_level(0 if lod_override==1 else 2)
			near_detail=human.lod==0
			figure_level=human.lod
			return
		if not is_inside_tree():return
		var camera:=get_viewport().get_camera_3d()
		if camera==null:return
		var viewport_height:float=get_viewport().get_visible_rect().size.y
		var projected:float
		if camera.projection==Camera3D.PROJECTION_ORTHOGONAL:
			projected=viewport_height*(human.height_m/6.5)/maxf(.1,camera.size)
		else:
			var distance=maxf(.05,camera.global_position.distance_to(global_position))
			projected=viewport_height*(human.height_m/6.5)/(2.*distance*tan(deg_to_rad(camera.fov)*.5))
		if camera.is_position_behind(global_position):
			projected=0.
		else:
			var screen:=camera.unproject_position(global_position)
			if not get_viewport().get_visible_rect().grow(70).has_point(screen):projected=0.
		var level=0 if projected>150. else (1 if projected>48. else 2)
		human.set_level(level)
		near_detail=level==0
		figure_level=level
		return
	if lod_override>=0:set_detail(lod_override==1);return
	if not is_inside_tree():return
	var camera:=get_viewport().get_camera_3d()
	if camera==null:return
	# Orthographic camera's physical distance is fixed, so base threshold on
	# on-screen projected height instead of misleading camera-to-figure distance.
	var viewport_height:float=get_viewport().get_visible_rect().size.y
	var pixels:float
	if camera.projection==Camera3D.PROJECTION_ORTHOGONAL:pixels=viewport_height*.57/maxf(.1,camera.size)
	else:pixels=viewport_height*.57/maxf(.1,camera.global_position.distance_to(global_position))
	var onscreen:=not camera.is_position_behind(global_position)
	if onscreen:
		var screen:=camera.unproject_position(global_position)
		onscreen=get_viewport().get_visible_rect().grow(70).has_point(screen)
	figure_level=0 if pixels>35 else (1 if pixels>17 else 2)
	set_detail(onscreen and pixels>=(36.0 if near_detail else 40.0))

var human_speed:=1.
var breath_clock:=0.
func _process(dt:float):
	if not is_visible_in_tree():return
	if human:
		human.tick(dt)
		detail_clock+=dt
		if detail_clock>.25:
			detail_clock=0.
			update_lod()
		if last_loaded and not human.frozen and human.accumulated==0.:
			update_carried_position()
		return
	breath_clock=fmod(breath_clock+dt*2.7,TAU)
	detail_clock+=dt
	if detail_clock>.2:
		detail_clock=0.
		update_lod()
		if hips and cargo:apply_costume(last_moving,last_loaded)

var costume:Node3D
var player:AnimationPlayer
var skin_key:=""
var working:=false
var figure_level:=0
var last_loaded:=false
var last_moving:=false

func update_carried_position():
	if human==null:return
	var mid:Vector3=human.position+human.hand_midpoint()
	var point=mid+Vector3(0,.018,.015)
	var ware=get_node_or_null("Traglast")
	if ware and ware is Node3D:
		var mesh_node=ware as MeshInstance3D
		var center=Vector3.ZERO
		if mesh_node and mesh_node.mesh:
			center=mesh_node.basis*mesh_node.mesh.get_aabb().get_center()
		ware.position=point-center
	cargo.position=(hips.transform*torso.transform).affine_inverse()*point

func apply_costume(moving:bool,loaded:bool)->bool:
	if human:
		last_loaded=loaded
		last_moving=moving
		cargo.visible=loaded and not has_node("Traglast")
		human.drive(moving,loaded,human_speed,0.)
		return true
	last_loaded=loaded
	last_moving=moving
	var role:=profession_name if profession_name!="" else ("loaded" if loaded else "carrier")
	var key:="%s/%s/%d"%[culture_name,role,figure_level]
	if skin_key!=key:
		skin_key=key
		if costume:
			remove_child(costume)
			costume.queue_free()
			costume=null
			player=null
		var scene=Pack.asset("carrier/"+culture_name) if profession_name=="" else null
		if not scene:scene=Delivery.fetch(culture_name,role,true,figure_level)
		hips.visible=scene==null
		if not scene:return false
		costume=scene.instantiate()
		var mesh=costume.find_children("*","MeshInstance3D",true,false)[0]
		var bounds:AABB=mesh.get_aabb()
		var fit:=.53/maxf(.1,bounds.size.y)
		costume.scale=Vector3.ONE*fit
		costume.position.y=-bounds.position.y*fit
		add_child(costume)
		player=Delivery.play(costume,"Stehen")
		if proxy:proxy.hide()
	if not costume:return false
	cargo.visible=loaded and not has_node("Traglast")
	if player:
		var clip:="Gehen" if moving else ("Arbeit" if working else "Stehen")
		if not player.has_animation(clip):clip="walk" if moving else "idle"
		if loaded and player.has_animation("carry"):clip="carry"
		if player.has_animation(clip) and player.current_animation!=clip:
			player.get_animation(clip).loop_mode=Animation.LOOP_LINEAR
			player.play(clip,.1)
			if not moving and not working:
				player.seek(float(get_instance_id()%97)/97.*player.get_animation(clip).length,true)
	return true

func animate(target:Vector3,dir:Vector3,dt:float,speed:float,loaded:bool):
	if human:
		if not initialized:
			position=target;rotation.y=atan2(dir.x,dir.z);initialized=true
		else:
			position=position.lerp(target,1.-exp(-dt*18.))
			rotation.y=lerp_angle(rotation.y,atan2(dir.x,dir.z),1.-exp(-dt*12.))
		phase=fmod(phase+dt*speed*14.,TAU)
		human_speed=speed
		last_loaded=loaded;last_moving=speed>0.
		cargo.visible=loaded and not has_node("Traglast")
		human.drive(speed>0.,loaded,speed,dt)
		return
	if torso:torso.rotation.z=0.
	if costume:costume.rotation.z=0.
	if not initialized:
		position=target;rotation.y=atan2(dir.x,dir.z);initialized=true
	else:
		position=position.lerp(target,1.-exp(-dt*18.))
		rotation.y=lerp_angle(rotation.y,atan2(dir.x,dir.z),1.-exp(-dt*12.))
	phase=fmod(phase+dt*speed*14.,TAU)
	var moving:=speed>0.
	if apply_costume(moving,loaded):
		if player:
			player.speed_scale=clampf(speed*(.88 if loaded else 1.),.6,3.) if moving else 1.
		return
	if not near_detail and lod_override<0 and profession_name.is_empty() and not custom_rig:
		var step:=posmod(roundi(phase*12./TAU),12) if moving else 12
		if proxy==null:
			proxy=MeshInstance3D.new()
			add_child(proxy)
		if not using_proxy:show_body(false)
		var key:=culture_name+tunic_color.to_html()+":"+str(step)+":"+str(loaded)
		if not poses.has(key):
			apply_pose(step*TAU/12.,moving,loaded)
			poses[key]=bake_body()
		if proxy.mesh!=poses[key]:
			proxy.mesh=poses[key]
			proxy.material_override=proxy.mesh.surface_get_material(0)
		cargo.visible=loaded and not has_node("Traglast")
		hips.position.y=.40+(cos(phase*2.)*.012-.012 if moving else 0.)
		torso.rotation.z=sin(phase)*.045 if moving else 0.
		torso.rotation.y=sin(phase)*(.04 if loaded else .11) if moving else 0.
		torso.rotation.x=-.085 if loaded else (.066 if moving else 0.)
		return
	if using_proxy:show_body(true)
	apply_pose(phase,moving,loaded)

func apply_pose(angle:float,moving:bool,loaded:bool):
	for i in range(2):
		var gait:=angle+i*PI
		var swing:=maxf(0.,cos(gait)) if moving else 0.
		var stride:=(sin(gait)+.06*sin(gait*3.))*(.49 if loaded else .62) if moving else 0.
		legs[i].rotation.x=stride-.28*swing
		shins[i].rotation.x=swing*swing*.79
		feet[i].rotation.x=-legs[i].rotation.x-shins[i].rotation.x+.28*swing if moving else 0.
		arms[i].rotation.x=-.96+.075*stride if loaded else -stride*.86
		forearms[i].rotation.x=-.44 if loaded else -.23-.21*maxf(0.,stride)
	var idle:=sin(breath_clock) if near_detail and not moving else 0.
	hips.position.y=.40+(cos(angle*2.)*.012-.012 if moving else idle*.003)
	hips.rotation.z=sin(angle)*(.019 if loaded else .038) if moving else 0.
	hips.rotation.y=-sin(angle)*.065 if moving else 0.
	torso.rotation.z=sin(angle)*(.03 if loaded else .052) if moving else 0.
	torso.rotation.y=sin(angle)*(.04 if loaded else .11) if moving else 0.
	torso.rotation.x=-.085 if loaded else (.066 if moving else idle*.017)
	cargo.visible=loaded and not has_node("Traglast")

# Only plain carriers use shared poses. Cargo remains on its original pivot.
var custom_rig:=false
var body_parts:Array[MeshInstance3D]=[]
var proxy:MeshInstance3D
var using_proxy:=false
static var poses:Dictionary={}

func show_body(full:bool):
	using_proxy=not full
	proxy.visible=not full
	for obj in body_parts:obj.visible=full

func bake_body()->ArrayMesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for obj in body_parts:
		var xform:=obj.transform
		var parent:=obj.get_parent()
		while parent!=self:
			xform=parent.transform*xform
			parent=parent.get_parent()
		var normal_matrix:=xform.basis.inverse().transposed()
		var shape:=obj.mesh
		if shape is CylinderMesh:
			var cylinder:=CylinderMesh.new()
			cylinder.height=1.
			cylinder.rings=0
			cylinder.radial_segments=8
			shape=cylinder
		if shape is SphereMesh:
			var ball:=SphereMesh.new()
			ball.radial_segments=6
			ball.rings=2
			shape=ball
		var data:=shape.surface_get_arrays(0)
		var vertices:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
		var normals:PackedVector3Array=data[Mesh.ARRAY_NORMAL]
		st.set_color(obj.material_override.albedo_color)
		for index in data[Mesh.ARRAY_INDEX]:
			st.set_normal((normal_matrix*normals[index]).normalized())
			st.add_vertex(xform*vertices[index])
	st.index()
	var mat:=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.vertex_color_is_srgb=true
	mat.roughness=.88
	st.set_material(mat)
	return st.commit()
