extends RefCounted
const Delivery=preload("res://delivery.gd")
const Pack=preload("res://werkstatt.gd")
# Shared presentation for both owners. Does not change simulation state.
const MillSails=preload("res://windmill_sails.gd")
const DETAIL_DIMS={"hq":Vector2(6.089,4.98),"bakery":Vector2(4.986,4.625),"mill":Vector2(4.116,3.923),"sawmill":Vector2(5.605,4.71)}
var architecture=preload("res://architecture_m12.gd").new()
var bounds_cache:Dictionary={}
var motions:Array=[]
func model_bounds(root:Node3D)->AABB:
	var stack:Array=[[root,Transform3D.IDENTITY]]
	var found:=false
	var result:=AABB()
	while not stack.is_empty():
		var pair:Array=stack.pop_back()
		var node:Node3D=pair[0]
		var transform:Transform3D=pair[1]*node.transform
		if node is MeshInstance3D and node.mesh!=null:
			var a:AABB=transform*node.mesh.get_aabb()
			result=result.merge(a) if found else a
			found=true
		for child in node.get_children():
			if child is Node3D:stack.append([child,transform])
	return result
static var contracts:Dictionary={}
static func contract(key:String)->Dictionary:
	if contracts.is_empty():
		for entry in JSON.parse_string(FileAccess.get_file_as_string("res://building_manifest.json")):
			contracts[entry.id]=entry
	return contracts.get(key,{})

func emergency(entry:Dictionary)->Node3D:
	var root:=Node3D.new()
	var size:Vector3=Vector3(entry.target_m[0],entry.target_m[1],entry.target_m[2])
	for i in 3:
		var node:=MeshInstance3D.new()
		var mesh:=BoxMesh.new()
		mesh.size=[size*Vector3(.92,.8,.92),size*Vector3(1,.2,1),size*Vector3(.24,.45,.04)][i]
		node.position=[Vector3(0,size.y*.4,0),Vector3(0,size.y*.9,0),Vector3(0,size.y*.225,size.z*.48)][i]
		var mat:=StandardMaterial3D.new()
		mat.albedo_color=[Color("#ddbb81"),Color("#833d23"),Color("#482810")][i]
		mesh.material=mat
		node.mesh=mesh
		root.add_child(node)
	return root

func instantiate(game,parent:Node3D,b:Dictionary,owner,p:Vector3,sz:Vector3,native_only:bool=false)->Node3D:
	var key:="building/%s/%s"%[owner.culture,b.type]
	var entry:=contract(key)
	if entry.is_empty():return null
	var path:="res://"+str(entry.path)
	var replacement=null if native_only else Pack.asset(key)
	if replacement==null and not native_only:
		var level:=0 if b.id<0 or game.zoom<22. else (1 if game.zoom<43. else 2)
		replacement=Delivery.fetch(owner.culture,b.type,false,level)
		if replacement:path="lieferung/%s/%d"%[key,level]
	var source=replacement
	if source==null:
		if not game.asset_cache.has(path) and ResourceLoader.exists(path):
			game.asset_cache[path]=load(path)
		source=game.asset_cache.get(path)
	var model:Node3D=source.instantiate() if source is PackedScene else null
	var fallback:=model==null
	if fallback:
		model=emergency(entry)
		path="emergency/"+key
	elif replacement:path="pack/"+path
	if not bounds_cache.has(path):bounds_cache[path]=model_bounds(model)
	var dims:AABB=bounds_cache[path]
	var sx:float=maxf(dims.size.x,.1)
	var sz0:float=maxf(dims.size.z,.1)
	var fit:float=minf(sz.x/sx,sz.z/sz0)
	# Root orientation matches six axial rotations. Center imported asymmetry within site.
	var angle:float=-b.rot*PI/3.
	model.scale=Vector3.ONE*fit
	model.rotation.y=angle
	var center:=dims.position+dims.size*.5
	var offset:=Vector3(center.x,dims.position.y,center.z)*fit
	model.position=p-offset.rotated(Vector3.UP,angle)
	model.name="Model_%s_%s"%[owner.culture,b.type]
	model.set_meta("building_type",b.type)
	model.set_meta("building_id",b.id)
	model.set_meta("asset_path",path)
	model.set_meta("contract",key)
	for label in entry.points:
		var coords:Array=entry.points[label]
		var point:=Marker3D.new()
		point.name="Site"+str(label)
		point.position=Vector3(center.x+float(coords[0])*sx/float(entry.target_m[0]),dims.position.y,center.z+float(coords[2])*sz0/float(entry.target_m[2]))
		model.add_child(point)
	if replacement or fallback:
		parent.add_child(model)
		if replacement:
			var player:=Delivery.play(model)
			var wheel=model.find_child("*_Muehle_Rad0*",true,false) if b.type=="mill" else null
			if wheel!=null:
				# Delivered mills turn around local X. Preserve their original pivot.
				if player:player.stop()
				wheel.name="MillSails"
				wheel.set_meta("wheel_axis",Vector3.RIGHT)
			elif player and b.id>=0:
				motions.append({"node":weakref(player),"kind":"clip","building":b})
				player.speed_scale=0.
		return model
	finish_model(model,owner.culture)
	architecture.decorate(model,b.type,owner.culture,dims)
	if b.type=="hq" and owner.culture=="alpine":
		var clock_scene:PackedScene=load("res://turmuhr.glb") as PackedScene if ResourceLoader.exists("res://turmuhr.glb") else null
		if clock_scene!=null:
			var clock:Node3D=clock_scene.instantiate()
			clock.rotation.x=PI*.5
			clock.scale=Vector3.ONE*.72
			clock.position=dims.get_center()+Vector3(0,minf(dims.size.y*.39,1.9)-dims.size.y*.5-.42,dims.size.z*.5+.09)
			model.add_child(clock)
	var detail:=model.get_node_or_null("ArchitecturalDetails") as MeshInstance3D
	if detail!=null and b.id>=0:
		detail.add_to_group("M12CloseArchitecture")
		detail.visible=game.zoom<38.
	parent.add_child(model)
	if b.id>=0 and b.type not in ["mill","sawmill"] and model.find_child("WaterWheel",true,false)==null and model.find_child("SawWheel",true,false)==null:
		model.add_to_group("M12StaticModels")
		set_overview(model,game.zoom>=38.)
	return model
func register_motion(model:Node3D,b:Dictionary):
	# Artists may supply purpose-named animated objects. Only animate real production
	# progress or ambient wind; this never credits goods.
	if model==null:return
	for entry in [["WaterWheel",Vector3.FORWARD,"rotate"],["SawWheel",Vector3.FORWARD,"rotate"]]:
		var part=model.find_child(entry[0],true,false) as Node3D
		if part!=null:
			motions.append({"node":weakref(part),"building":b,"axis":entry[1],"kind":entry[2],"basis":part.transform,"initial":part.position})
func update_motions(dt:float,effects:bool,tempo:float=1.):
	for i in range(motions.size()-1,-1,-1):
		var m:Dictionary=motions[i]
		var part=m.node.get_ref()
		if part==null:motions.remove_at(i);continue
		var b:Dictionary=m.building
		if m.kind=="clip":
			part.speed_scale=tempo if effects and b.get("working",false) else 0.
			continue
		if m.kind=="hoist":
			var cable=m.cable.get_ref()
			if cable:
				var active:bool=effects and not b.get("paused",false) and b.get("working",false)
				var lift:float=.46+.28*cos(float(b.get("progress",0.))*1.9) if active else part.position.y
				part.position.y=lift
				cable.scale.y=(.92-lift)/.8
				cable.position.y=(.92+lift)*.5
			continue
		if not effects or b.get("paused",false) or not b.get("profession_tool",false):continue
		var progress:float=float(b.get("progress",0.))
		# If progress stalls, visual transform stalls too.
		if m.kind=="rotate":
			part.transform=m.basis.rotated_local(m.axis,progress*3.)
		elif m.kind=="rock":
			part.transform=m.basis.rotated_local(m.axis,sin(progress*8.)*.32)
		else:
			part.position=m.initial+m.axis*sin(progress*12.)*.15

func civil_site(game,parent:Node3D,b:Dictionary,owner,p:Vector3,sz:Vector3):
	var stage:=Node3D.new()
	stage.name="SiteGeometry"
	stage.position=p
	stage.rotation.y=-b.rot*PI/3.
	parent.add_child(stage)
	var phase_index:=1 if int(b.get("phase",0))<2 else 2
	var source=Delivery.fetch(owner.culture,b.type,false,0,phase_index)
	if source and (int(b.get("phase",0))>0 or b.get("phase_paid",false)):
		var mesh:Node3D=source.instantiate()
		var bounds:=model_bounds(mesh)
		var fit:=minf(sz.x/maxf(.1,bounds.size.x),sz.z/maxf(.1,bounds.size.z))
		mesh.scale=Vector3.ONE*fit
		var center:=bounds.get_center()
		mesh.position=-Vector3(center.x,bounds.position.y,center.z)*fit
		mesh.name="Bauphase%d"%phase_index
		stage.add_child(mesh)
	var w:float=sz.x
	var d:float=sz.z
	var phase:int=int(b.get("phase",0))
	var paid:bool=b.get("phase_paid",false)
	var culture:String=owner.culture
	var timber:Color={"alpine":Color("#81522f"),"highland":Color("#6b6453"),"river":Color("#b28a52")}[culture]
	var stone:Color={"alpine":Color("#8d9496"),"highland":Color("#818179"),"river":Color("#b88662")}[culture]
	var wall:Color={"alpine":Color("#b99966"),"highland":Color("#9a8b76"),"river":Color("#ba8952")}[culture]
	game.box(stage,Vector3(0,.018,0),Vector3(w,.036,d),Color("#68543c")).material_override=preload("res://plinth.tres")
	# Survey pegs and string outline rotate with the same footprint and entrance.
	for x in [-.44,.44]:
		for z in [-.44,.44]:
			game.box(stage,Vector3(x*w,.11,z*d),Vector3(.034,.22,.034),timber)
	for z in [-.44,.44]:game.box(stage,Vector3(0,.125,z*d),Vector3(w*.88,.013,.013),Color("#ead3a1"))
	for x in [-.44,.44]:game.box(stage,Vector3(x*w,.125,0),Vector3(.013,.013,d*.88),Color("#ead3a1"))
	if phase==0 and paid or phase==1 and not paid:
		for i in range(4):
			game.box(stage,Vector3((i-1.5)*w*.19,.045,0),Vector3(w*.17,.025,d*.74),Color("#946c47"))
	if phase>=1 and (phase>1 or paid):
		# Courses of offset stones rather than a single cuboid; culture material and
		# actual footprint determine spacing. No colliders or new game terrain.
		for row in range(2):
			for i in range(maxi(3,ceili(w/.15))):
				for z in [-.38,.38]:
					var count:=maxi(3,ceili(w/.15))
					var x:float=(float(i)+.5)/count*w*.86-w*.43
					game.box(stage,Vector3(x,.055+row*.065,z*d),Vector3(w*.84/count,.06,.095),stone.lightened(float((i+row)%3)*.06))
			for i in range(maxi(3,ceili(d/.15))):
				for x in [-.40,.40]:
					var count:=maxi(3,ceili(d/.15))
					var z:float=(float(i)+.5)/count*d*.72-d*.36
					game.box(stage,Vector3(x*w,.055+row*.065,z),Vector3(.09,.06,d*.70/count),stone.darkened(float((i+row)%3)*.05))
	if phase>=2 and (phase>2 or paid):
		var h:float=.50+minf(w,d)*.17
		if b.type in ["tower","scouttower","fortress"]:h*=1.6
		for x in [-.38,.38]:
			for z in [-.36,.36]:
				game.box(stage,Vector3(x*w,h/2+.1,z*d),Vector3(.075,h,.075),timber)
			game.box(stage,Vector3(x*w,h+.10,0),Vector3(.075,.075,d*.78),timber)
		for z in [-.36,.36]:game.box(stage,Vector3(0,h+.1,z*d),Vector3(w*.84,.075,.075),timber)
		for x in [-.42,.42]:
			var brace=game.box(stage,Vector3(x*w,h*.5+.08,0),Vector3(.035,h,.035),timber.lightened(.12))
			brace.rotation.x=.45
		if owner.has_rafters(b):
			var rise:=w*.29
			for z in [-.36,0.,.36]:
				for side in [-1.,1.]:
					var beam=game.box(stage,Vector3(side*w*.2,h+.12+rise*.5,z*d),Vector3(Vector2(w*.4,rise).length(),.055,.055),timber.lightened(.18))
					beam.rotation.z=-side*atan2(rise,w*.4)
			game.box(stage,Vector3(0,h+.12+rise,0),Vector3(.06,.06,d*.88),timber)
		if source and phase>=3 and paid:
			for z in [-.48,.48]:
				game.box(stage,Vector3(0,h*.53,z*d),Vector3(w*.94,.04,.09),timber)
		if not source and phase>=3 and paid:
			# Actual raw structure visible between timber posts, with entrance gap.
			for z in [-.35,.35]:
				for i in range(maxi(3,ceili(w/.12))):
					if z>0 and i==ceili(w/.12)/2:continue
					var count:=maxi(3,ceili(w/.12))
					var x:float=(float(i)+.5)/count*w*.76-w*.38
					game.box(stage,Vector3(x,h*.37+.12,z*d),Vector3(w*.72/count,h*.64,.075),wall.lightened(float(i%3)*.05))
			for x in [-.36,.36]:
				game.box(stage,Vector3(x*w,h*.37+.12,0),Vector3(.075,h*.64,d*.75),wall)
			for k in range(3):
				var rafter=game.box(stage,Vector3((k-1)*w*.28,h+.18,0),Vector3(.04,.04,d*.85),timber)
				rafter.rotation.x=.14
	# Visible only actually stored goods. Distinct resource silhouettes and stack cap.
	var offset:=0
	for res in b.stock:
		for n in range(mini(6,int(b.stock[res]))):
			var x:float=-w*.32+(offset%4)*.1
			var z:float=d*.42+((offset/4)%3)*.08
			var y:float=.06+(offset/12)*.08
			var s:=Vector3(.105,.08,.105)
			if res in ["wood","boards"]:s=Vector3(.16,.045,.075)
			elif res in ["stone","brick","clay"]:s=Vector3(.09,.07,.07)
			var pile=preload("res://wares.gd").show_item(stage,res,Vector3(x,y,z),s.x)
			if not pile:pile=game.box(stage,Vector3(x,y,z),s,game.goods_color(res))
			pile.set_meta("physical_resource",res)
			offset+=1
	return stage

var finishes:Dictionary={}
func finish_model(model:Node3D,culture:String):
	for node in model.find_children("*","MeshInstance3D",true,false):
		if node.mesh==null:continue
		var active_mat:Material=node.get_active_material(0) if node.mesh.get_surface_count()>0 else null
		if active_mat is StandardMaterial3D and (active_mat.albedo_texture!=null or active_mat.normal_texture!=null):continue
		var key:String=String(node.name).to_lower()
		var shade:=Color.WHITE
		var kind:=0
		if "slate" in key or "roof" in key:
			kind=1
			shade={"alpine":Color("#874831"),"highland":Color("#484052"),"river":Color("#276076")}[culture]
		elif "stone" in key:
			kind=2
			shade=Color("#b68a58") if culture=="river" else Color("#847765")
		elif "timber" in key or "_wood" in key:
			kind=3
			shade=Color("#663919")
		elif "glass" in key:
			kind=4
			shade=Color("#353126")
		elif "wall" in key or "lime" in key:
			shade=Color("#b9804f") if culture=="river" else Color("#c7a57b")
		elif "trim" in key or "iron" in key:
			kind=5
			shade=Color("#766e64") if "iron" in key else Color("#c98533")
		elif "clay" in key:shade=Color("#a55734")
		else:continue
		if "light" in key or key.ends_with("1"):shade=shade.lightened(.084)
		if "dark" in key or key.ends_with("3"):shade=shade.darkened(.16)
		var signature:=str(kind)+shade.to_html()
		if not finishes.has(signature):
			var m:=ShaderMaterial.new()
			m.shader=preload("res://craft.gdshader")
			apply_finish(m,kind,shade)
			m.set_shader_parameter("kind",kind)
			var normal=Pack.asset("normal/"+str(kind))
			m.set_shader_parameter("relief",normal if normal is Texture2D else (load("res://ziegel_normal.png") if ResourceLoader.exists("res://ziegel_normal.png") else null))
			finishes[signature]=m
		node.material_override=finishes[signature]

# One draw per static building in the overview. Bake only once per GLB and
# keep the original scene and its material assignments for the close view.
var overview_meshes:Dictionary={}
func bake_overview(model:Node3D,parts:Array)->ArrayMesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for part in parts:
		if part.name=="ArchitecturalDetails":continue
		var tr:Transform3D=part.transform
		var parent=part.get_parent()
		while parent!=model:
			tr=parent.transform*tr
			parent=parent.get_parent()
		var normals_tr:=tr.basis.inverse().transposed()
		for index in range(part.mesh.get_surface_count()):
			var mat:Material=part.get_active_material(index)
			var color:=Color("#927657")
			if mat is ShaderMaterial and mat.shader==preload("res://craft.gdshader"):
				color=mat.get_shader_parameter("pigment")
			elif mat is StandardMaterial3D:
				color=mat.albedo_color
				if mat.albedo_texture!=null:color=Color("#997657")
			var data:Array=part.mesh.surface_get_arrays(index)
			var vertices:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
			var normals:PackedVector3Array=data[Mesh.ARRAY_NORMAL]
			var indices=data[Mesh.ARRAY_INDEX]
			if indices==null or indices.is_empty():indices=range(vertices.size())
			st.set_color(color.darkened(.17))
			for j in indices:
				st.set_normal((normals_tr*normals[j]).normalized())
				st.add_vertex(tr*vertices[j])
	st.index()
	var material:=StandardMaterial3D.new()
	material.vertex_color_use_as_albedo=true
	material.vertex_color_is_srgb=true
	material.roughness=.92
	st.set_material(material)
	return st.commit()

func set_overview(model:Node3D,far:bool):
	var proxy:=model.get_node_or_null("OverviewMesh") as MeshInstance3D
	if not far and proxy==null:return
	if proxy==null:
		var parts:=model.find_children("*","MeshInstance3D",true,false)
		var path:String=model.get_meta("asset_path")
		if not overview_meshes.has(path):overview_meshes[path]=bake_overview(model,parts)
		proxy=MeshInstance3D.new()
		proxy.name="OverviewMesh"
		proxy.mesh=overview_meshes[path]
		model.add_child(proxy)
		proxy.set_meta("parts",parts)
	for part in proxy.get_meta("parts"):part.visible=not far
	proxy.visible=far

func add_hoist(game,model,b):
	var hook:=Node3D.new()
	hook.name="Ladung"
	model.add_child(hook)
	hook.position=Vector3(1.09,.75,-.53)
	game.box(hook,Vector3.ZERO,Vector3(.24,.22,.24),Color("#a26a36"))
	for side in [-1,1]:
		game.box(hook,Vector3(side*.081,0,0),Vector3(.021,.235,.25),Color("#47382d"))
	var cable=game.box(model,Vector3(1.09,.76,-.53),Vector3(.015,.8,.015),Color("#674127"))
	motions.append({"node":weakref(hook),"building":b,"kind":"hoist","cable":weakref(cable)})

func apply_finish(m:ShaderMaterial,kind:int,shade:Color):
	Pack.start()
	var table=Pack.manifest.get("materials",{})
	var entry=table.get(str(kind),{}) if table is Dictionary else {}
	if not entry is Dictionary:entry={}
	var color=entry.get("pigment","")
	if color is String and Color.html_is_valid(color):shade=Color.html(color)
	m.set_shader_parameter("pigment",shade)
	var defaults={
		"surface_roughness":{4:.24,5:.34,1:.66}.get(kind,.86),
		"metal_fraction":.78 if kind==5 else 0.,
		"reflectance":.78 if kind==4 else .42,
		"relief_strength":{1:.52,2:.32}.get(kind,0.)
	}
	for key in defaults:
		var value=entry.get(key)
		if not (value is float or value is int) or not is_finite(float(value)):value=defaults[key]
		m.set_shader_parameter(key,clampf(float(value),0.,1.))
