extends Node3D
const Delivery=preload("res://delivery.gd")
const Pack=preload("res://werkstatt.gd")
# Original modular low-poly figure. All poses remain driven by callers' real sim state.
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
	var m:=StandardMaterial3D.new();m.albedo_color=color.darkened(.08);m.roughness=.78;m.metallic_specular=.36;m.diffuse_mode=BaseMaterial3D.DIFFUSE_BURLEY;m.rim_enabled=true;m.rim=.16;m.rim_tint=.35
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
	scale=Vector3.ONE*1.08
	culture_name=culture;tunic_color=color
	var skin:=Color("#dab58d") if culture!="river" else Color("#cda982")
	var shadow_skin:=skin.darkened(.17)
	var cloth:=Color("#877e72")
	var shoes:=Color("#493b2b")
	var hide:=Color("#785638")
	var accent:Color={"alpine":Color("#487348"),"highland":Color("#4c508d"),"river":Color("#3a8b87")}[culture]
	hips=Node3D.new();hips.position.y=.23;add_child(hips)
	torso=Node3D.new();hips.add_child(torso)
	# broad shoulders, tapered waist, overlapping cloth panels.
	part(torso,Vector3(0,.15,0),Vector3(.26,.31,.18),color)
	part(torso,Vector3(0,.035,0),Vector3(.25,.095,.18),color.darkened(.09))
	part(torso,Vector3(0,.06,0),Vector3(.27,.045,.20),hide,"box")
	part(torso,Vector3(0,.06,.105),Vector3(.055,.041,.016),Color("#c8ad68"),"box",true)
	part(torso,Vector3(0,.22,.094),Vector3(.045,.15,.02),accent.darkened(.2),"box",true)
	for y in [.18,.23,.28]:part(torso,Vector3(.032,y,.097),Vector3(.022,.022,.015),Color("#c7b185"),"sphere",true)
	# Woven sash, shoulder clasp and leather satchel.
	var sash:=part(torso,Vector3(0,.175,.109),Vector3(.045,.274,.021),hide,"box",true)
	sash.rotation.z=-.66
	part(torso,Vector3(.068,.26,.124),Vector3(.05,.05,.023),Color("#edc67c"),"sphere",true)
	part(torso,Vector3(-.129,.065,.042),Vector3(.085,.105,.113),hide,"box",true)
	part(torso,Vector3(-.13,.089,.047),Vector3(.09,.03,.118),hide.lightened(.21),"box",true)
	# Neck, shaped head, ears, cheeks and readable face.
	part(torso,Vector3(0,.298,0),Vector3(.095,.105,.091),shadow_skin)
	part(torso,Vector3(0,.365,0),Vector3(.195,.238,.187),skin)
	part(torso,Vector3(0,.321,.035),Vector3(.142,.075,.136),skin)
	for side in [-1,1]:
		part(torso,Vector3(side*.096,.365,0),Vector3(.036,.052,.04),shadow_skin,"sphere",true)
		part(torso,Vector3(side*.041,.386,.088),Vector3(.050,.021,.018),Color("#e9dfcb"),"sphere",true)
		part(torso,Vector3(side*.039,.385,.099),Vector3(.022,.020,.013),Color("#382c22"),"sphere",true)
		part(torso,Vector3(side*.036,.390,.108),Vector3(.007,.007,.006),Color("#fff9ea"),"sphere",true)
		part(torso,Vector3(side*.061,.354,.076),Vector3(.041,.024,.021),skin.lerp(Color("#bb5f41"),.33),"sphere",true)
		var brow:=part(torso,Vector3(side*.04,.407,.084),Vector3(.050,.013,.018),Color("#543a28"),"box",true)
		brow.rotation.z=side*-.12
	part(torso,Vector3(0,.356,.097),Vector3(.043,.058,.040),skin,"sphere",true)
	part(torso,Vector3(0,.324,.108),Vector3(.055,.010,.009),Color("#9a5b47"),"box",true)
	part(torso,Vector3(0,.435,-.016),Vector3(.202,.112,.205),Color("#68462c"))
	for side in [-1,1]:
		part(torso,Vector3(side*.082,.400,-.045),Vector3(.045,.098,.075),Color("#68462c"),"sphere",true)
	# Different original hats and silhouette by culture (not a historic copy).
	if culture=="alpine":
		part(torso,Vector3(0,.454,-.005),Vector3(.24,.044,.23),Color("#4d4934"),"cylinder")
		part(torso,Vector3(0,.487,-.012),Vector3(.169,.082,.164),Color("#5b5c3c"))
		part(torso,Vector3(0,.464,-.007),Vector3(.18,.022,.172),hide,"cylinder",true)
		var feather:=part(torso,Vector3(.092,.505,-.01),Vector3(.022,.11,.015),Color("#e2cd9b"),"box",true);feather.rotation.z=-.42
	elif culture=="highland":
		part(torso,Vector3(0,.471,-.008),Vector3(.238,.088,.232),accent.darkened(.12))
		part(torso,Vector3(0,.447,0),Vector3(.202,.024,.20),Color("#282b3d"),"cylinder")
		part(torso,Vector3(0,.515,0),Vector3(.028,.028,.028),Color("#bd795d"),"sphere",true)
		# short layered wool overskirt with subtle alternating stripes
		part(hips,Vector3(0,-.045,0),Vector3(.287,.17,.22),Color("#58536c"),"cylinder")
		for x in [-.09,0.,.09]:part(hips,Vector3(x,-.045,.109),Vector3(.018,.155,.014),Color("#c4a87c"),"box",true)
		part(hips,Vector3(0,.013,.119),Vector3(.079,.076,.044),hide,"sphere",true)
	else:
		part(torso,Vector3(0,.455,-.008),Vector3(.24,.042,.234),Color("#b39968"),"cylinder")
		part(torso,Vector3(0,.480,-.008),Vector3(.18,.075,.178),Color("#d0bd9b"))
		part(torso,Vector3(0,.456,-.008),Vector3(.19,.030,.188),accent,"cylinder",true)
		part(torso,Vector3(.085,.433,-.024),Vector3(.045,.09,.04),accent,"box",true)
	for side in [-1,1]:
		var leg:=Node3D.new();hips.add_child(leg);leg.position=Vector3(side*.07,0,0);legs.append(leg)
		part(leg,Vector3(0,-.056,0),Vector3(.10,.145,.105),cloth)
		var shin:=Node3D.new();leg.add_child(shin);shin.position=Vector3(0,-.105,0);shins.append(shin)
		part(shin,Vector3(0,-.052,0),Vector3(.088,.13,.092),cloth.darkened(.13))
		var foot:=Node3D.new();shin.add_child(foot);foot.position=Vector3(0,-.095,0);feet.append(foot)
		part(foot,Vector3(0,-.022,.031),Vector3(.11,.076,.16),shoes)
		part(foot,Vector3(0,-.053,.028),Vector3(.107,.019,.157),Color("#322920"),"box",true)
		part(foot,Vector3(0,-.004,.057),Vector3(.082,.017,.041),hide,"box",true)
		var collar:=part(torso,Vector3(side*.045,.265,.096),Vector3(.104,.042,.028),Color("#f4dfb1"),"box",true)
		collar.rotation.z=side*.51
		var arm:=Node3D.new();torso.add_child(arm);arm.position=Vector3(side*.139,.22,0);arms.append(arm)
		part(arm,Vector3(0,-.065,0),Vector3(.108,.158,.113),accent)
		var forearm:=Node3D.new();arm.add_child(forearm);forearm.position=Vector3(0,-.125,0);forearms.append(forearm)
		part(forearm,Vector3(0,-.036,0),Vector3(.087,.097,.088),accent.darkened(.07))
		part(forearm,Vector3(0,-.069,0),Vector3(.093,.025,.089),hide,"cylinder",true)
		part(forearm,Vector3(0,-.099,.02),Vector3(.085,.091,.085),skin)
		part(forearm,Vector3(side*.035,-.096,.04),Vector3(.038,.044,.037),skin,"sphere",true)
	cargo=Node3D.new();cargo.position=Vector3(0,.13,.14);torso.add_child(cargo)
	sculpt(cargo,Vector3.ZERO,Vector3(.22,.19,.19),Color("#bc995e"),false)
	sculpt(cargo,Vector3(0,0,.099),Vector3(.21,.035,.01),shoes,false)
	cargo.visible=false
	# Models placed as static profession/garrison nodes also select a LOD.
	set_process(true)
	update_lod()

func set_profession(role:String):
	if profession_name==role:return
	profession_name=role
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

var breath_clock:=0.
func _process(dt:float):
	if not is_visible_in_tree():return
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

func apply_costume(moving:bool,loaded:bool)->bool:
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
	cargo.visible=loaded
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
		cargo.visible=loaded
		hips.position.y=.23+(cos(phase*2.)*.012-.012 if moving else 0.)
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
	hips.position.y=.23+(cos(angle*2.)*.012-.012 if moving else idle*.003)
	hips.rotation.z=sin(angle)*(.019 if loaded else .038) if moving else 0.
	hips.rotation.y=-sin(angle)*.065 if moving else 0.
	torso.rotation.z=sin(angle)*(.03 if loaded else .052) if moving else 0.
	torso.rotation.y=sin(angle)*(.04 if loaded else .11) if moving else 0.
	torso.rotation.x=-.085 if loaded else (.066 if moving else idle*.017)
	cargo.visible=loaded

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
