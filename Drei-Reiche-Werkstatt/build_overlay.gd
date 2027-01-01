extends Node3D
## M6 construction-site map: each icon carries a genuine placement witness.
const Hex=preload("res://hex_grid.gd")
const ORDER=["large","medium","small"]
const COLORS={"small":Color("#79d7ff"),"medium":Color("#98ed8e"),"large":Color("#f8ce72"),"mine":Color("#f0a8e7"),"flag":Color("#ffd93b")}
const MAX_RADIUS=24
const MAX_MARKERS=460
const CLASS_FILTER=["small","medium","large","mine","flag"]
var game:Node3D
var icon_nodes:Dictionary={}
var candidates:Dictionary={}
var legal_cache:Dictionary={}
var catalogue_key=""
var revision_key=""
var last_view_key=""
var preview_plan:=""
var show_sites:=false
var last_active=false
var tooltip:Label
var visible_markers:Dictionary={}
var limited=false
var preview_mesh:MeshInstance3D

func setup(owner:Node3D):
	game=owner
	name="BuildSiteOverlay"
	for kind in CLASS_FILTER:
		var inst:=MultiMeshInstance3D.new()
		inst.name="BuildSites_"+kind
		inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.mesh=make_icon(kind)
		inst.multimesh=mm
		add_child(inst)
		icon_nodes[kind]=inst
	preview_mesh=MeshInstance3D.new()
	preview_mesh.name="RoadNextEdge"
	preview_mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(preview_mesh)
	var layer:=CanvasLayer.new()
	layer.layer=2
	add_child(layer)
	tooltip=Label.new()
	tooltip.name="BuildSiteLegend"
	tooltip.mouse_filter=Control.MOUSE_FILTER_IGNORE
	tooltip.add_theme_color_override("font_color",Color("#fff6cc"))
	var panel:=StyleBoxFlat.new()
	panel.bg_color=Color("#162223e8")
	panel.content_margin_left=8
	panel.content_margin_right=8
	panel.content_margin_top=4
	panel.content_margin_bottom=4
	panel.corner_radius_top_left=6
	panel.corner_radius_top_right=6
	panel.corner_radius_bottom_left=6
	panel.corner_radius_bottom_right=6
	tooltip.add_theme_stylebox_override("normal",panel)
	layer.add_child(tooltip)
	hide_overlay()

func hide_overlay():
	visible=false
	if tooltip!=null:tooltip.hide()
	last_active=false

# A representative for each shape and type-dependent resource requirement; 
# generic types with an identical footprint have identical placement rules in M6.
func prepare_catalogue(sim):
	candidates.clear()
	var shape_keys:Dictionary={}
	for id in sim.catalogue:
		if id=="hq" or not sim.catalogue[id].enabled:continue
		var kind:String=sim.build_class(id)
		if not candidates.has(kind):candidates[kind]=[]
		var raw:Array=sim.catalogue[id].size
		var restriction:String=id if id in ["wood","quarry","fish","irrigation","clay"] or kind=="mine" else ""
		var key:="%s:%s:%s:%s"%[kind,raw[0],raw[1],restriction]
		if shape_keys.has(key):continue
		shape_keys[key]=true
		candidates[kind].append(id)
	# Try unconditional witnesses before terrain-specific classes of equal footprint.
	for kind in ORDER:
		if candidates.has(kind):candidates[kind].sort_custom(func(a,b):return int(a in ["wood","quarry","fish","irrigation","clay"])<int(b in ["wood","quarry","fish","irrigation","clay"]))

# Empty classification = no legal site. Returned witness is independently recheckable.
func classify(sim,p:Vector2i,rot:int)->Dictionary:
	if not sim.tiles.has(p) or not sim.tiles[p].seen or not sim.owned(p):return {}
	var t:Dictionary=sim.tiles[p]
	if t.water or t.trees>0 or sim.occupied.has(p) or sim.flags.has(p) or sim.foreign_occupied(p):return {}
	if sim.road_cells.has(p):
		return {"class":"flag","type":"flag"} if sim.flag_reason(p)=="" else {}
	if String(t.ore)!="":
		if not t.known:return {}
		for id in candidates.get("mine",[]):
			if sim.mine_ore(id)==String(t.ore) and sim.placement(id,p,rot)=="":return {"class":"mine","type":id}
		return {}
	for kind in ORDER:
		for id in candidates.get(kind,[]):
			if sim.placement(id,p,rot)=="":return {"class":kind,"type":id}
	if sim.flag_reason(p)=="":return {"class":"flag","type":"flag"}
	return {}

func update():
	if game==null or game.sim==null or game.camera==null or game.sim.tiles.is_empty():return
	var sim=game.sim
	var mode:String=game.selection
	var active:bool=show_sites or mode in ["road","flag"] or (sim.catalogue.has(mode) and mode!="hq" and sim.catalogue[mode].enabled)
	if not active:
		hide_overlay()
		return
	visible=true
	var ck:="%s:%s:%s"%[sim.get_instance_id(),sim.culture,sim.catalogue.size()]
	if ck!=catalogue_key:
		prepare_catalogue(sim)
		catalogue_key=ck
		revision_key=""
	var new_rev:="%s:%s:%s"%[sim.revision,game.rotation_index,preview_plan]
	if new_rev!=revision_key:
		legal_cache.clear()
		revision_key=new_rev
		last_view_key=""
	var center:=Hex.cell(Vector2(game.focus.x,game.focus.z))
	var view_key:="%s:%s:%s:%s:%s"%[center,snappedf(game.zoom,1.0),snappedf(game.yaw,.08),mode,game.get_viewport().get_visible_rect().size]
	if mode=="road":
		visible_markers.clear()
		for icon in icon_nodes.values():icon.multimesh.visible_instance_count=0
		last_view_key=""
	elif view_key!=last_view_key or not last_active:
		refresh_visible(sim,center)
		last_view_key=view_key
	last_active=true
	update_preview()
	update_tooltip()

func refresh_visible(sim,center:Vector2i):
	var camera:Camera3D=game.camera
	var rect:Rect2=game.get_viewport().get_visible_rect().grow(12.)
	var by_kind:Dictionary={}
	for kind in CLASS_FILTER:by_kind[kind]=[]
	visible_markers.clear()
	var wanted_radius:=int(ceil(game.zoom*1.1))+3
	var radius:=mini(MAX_RADIUS,wanted_radius)
	var all:=Hex.range_cells(center,radius)
	all.sort_custom(func(a,b):return Hex.distance(a,center)<Hex.distance(b,center))
	limited=wanted_radius>MAX_RADIUS
	for p in all:
		if visible_markers.size()>=MAX_MARKERS:
			limited=true
			break
		if not sim.tiles.has(p) or not sim.tiles[p].seen:continue
		var pos:Vector3=game.position_of(p)
		if camera.is_position_behind(pos) or not rect.has_point(camera.unproject_position(pos)):continue
		if not legal_cache.has(p):
			if preview_plan.is_empty():
				legal_cache[p]=classify(sim,p,game.rotation_index)
			elif sim.placement(preview_plan,p,game.rotation_index)=="":
				legal_cache[p]={"class":sim.build_class(preview_plan),"type":preview_plan}
			else:legal_cache[p]={}
		var data:Dictionary=legal_cache[p]
		if data.is_empty():continue
		# Icons remain one per cell. At distant zooms a bounded window is sampled.
		visible_markers[p]=data
		by_kind[data["class"]].append(pos+Vector3(0,.29,0))
	for kind in CLASS_FILTER:
		var mm:MultiMesh=icon_nodes[kind].multimesh
		var positions:Array=by_kind[kind]
		mm.instance_count=positions.size()
		mm.visible_instance_count=-1
		for i in range(positions.size()):
			var size:=clampf(game.zoom*.023,.30,.64)
			if kind in ORDER:
				var right:=camera.global_basis.x
				var orientation:=Basis(Vector3.UP,atan2(-right.z,right.x)-.65)
				mm.set_instance_transform(i,Transform3D(orientation.scaled(Vector3.ONE*size),positions[i]-Vector3.UP*.21))
				continue
			mm.set_instance_transform(i,Transform3D(camera.global_basis*Basis(Vector3.RIGHT,PI*.5).scaled(Vector3(size,size,.2)),positions[i]))

func polygon(st:SurfaceTool,points:Array,col:Color,y:float=0.):
	for i in range(1,points.size()-1):
		for index in [0,i,i+1]:
			st.set_color(col)
			var p:Vector2=points[index]
			st.add_vertex(Vector3(p.x,y,p.y))

func rectangle(st:SurfaceTool,x0:float,z0:float,x1:float,z1:float,col:Color,y:float=0.):
	polygon(st,[Vector2(x0,z0),Vector2(x1,z0),Vector2(x1,z1),Vector2(x0,z1)],col,y)

func face(st:SurfaceTool,points:Array,tint:Color):
	st.set_color(tint)
	for i in range(1,points.size()-1):
		for j in [0,i,i+1]:st.add_vertex(points[j])

# Painted facets stay legible in snow and at the edge of the fog.
func turret(st:SurfaceTool,base:Vector3,height:float,r:float):
	var top:=base+Vector3.UP*height
	for j in 4:
		var a:=Vector3(r,0,r).rotated(Vector3.UP,j*PI*.5)
		var b:=a.rotated(Vector3.UP,PI*.5)
		var mid:=(a+b)*.52
		face(st,[base+a,base+b,top+b,top+a],Color("#ff7317") if j%2 else Color("#bc2607"))
		face(st,[top+a*1.21,top+b*1.21,top+Vector3.UP*.27],Color("#ffcf0a") if j%2 else Color("#ff9004"))
		face(st,[top+a*1.21,top+b*1.21,top+b*1.21-Vector3.UP*.052,top+a*1.21-Vector3.UP*.052],Color("#fff692"))
		var slot:=top+mid-Vector3.UP*.12
		var u:=(a-b)*.13
		face(st,[slot-u,slot+u,slot+u-Vector3.UP*.2,slot-u-Vector3.UP*.2],Color("#561203"))
		var tip:=top+Vector3.UP*.31
		face(st,[tip+a*.48,tip+b*.48,tip+Vector3.UP*.105],Color("#fff390"))
		face(st,[tip+a*.48,tip+b*.48,tip-Vector3.UP*.095],Color("#bd690a"))

func castle(st:SurfaceTool):
	for side:float in [-1.,1.]:
		turret(st,Vector3(side*.31,0,0),.79,.179)
		var z:=side*.238
		face(st,[Vector3(-.32,0,z),Vector3(.32,0,z),Vector3(.32,.54,z),Vector3(-.32,.54,z)],Color("#ea4109"))
		face(st,[Vector3(-.108,0,z*1.01),Vector3(.108,0,z*1.01),Vector3(.108,.29,z*1.01),Vector3(0,.37,z*1.01),Vector3(-.108,.29,z*1.01)],Color("#501502"))
		for i in 3:
			var x:=float(i-1)*.19
			face(st,[Vector3(x-.06,.54,z),Vector3(x+.06,.54,z),Vector3(x+.06,.65,z),Vector3(x-.06,.65,z)],Color("#ffbe19"))
	face(st,[Vector3(-.32,.54,-.238),Vector3(.32,.54,-.238),Vector3(.32,.54,.238),Vector3(-.32,.54,.238)],Color("#ffb000"))

func miniature(st:SurfaceTool,kind:String):
	if kind=="large":
		castle(st)
		return
	if kind=="medium":turret(st,Vector3(.29,0,-.17),.74,.16)
	var tier:int={"small":1,"medium":2,"large":3}[kind]
	var w:=.25+.045*tier
	var d:=.29+.022*tier
	var h:=.28+.09*tier
	var dark:=Color("#651d0a")
	var gold:=Color("#ffdd40")
	for side:float in [-1.,1.]:
		var z:=side*d
		face(st,[Vector3(-w,0,z),Vector3(w,0,z),Vector3(w,h,z),Vector3(0,h+.33,z),Vector3(-w,h,z)],Color("#ff6713"))
		var x:=side*w
		face(st,[Vector3(x,0,-d),Vector3(x,0,d),Vector3(x,h,d),Vector3(x,h,-d)],Color("#bd300d"))
		var edge:=side*(w+.07)
		face(st,[Vector3(edge,h-.03,-d-.06),Vector3(edge,h-.03,d+.06),Vector3(0,h+.36,d+.06),Vector3(0,h+.36,-d-.06)],gold if side<0 else Color("#ff9e05"))
		for i in tier:
			var u:float=(i-(tier-1)*.5)*.212
			var y:=.005 if i==0 else .15
			face(st,[Vector3(u-.061,y,z*1.012),Vector3(u+.061,y,z*1.012),Vector3(u+.061,h-.07,z*1.012),Vector3(u-.061,h-.07,z*1.012)],dark)
			face(st,[Vector3(x*1.012,.13,u-.05),Vector3(x*1.012,.13,u+.05),Vector3(x*1.012,h-.06,u+.05),Vector3(x*1.012,h-.06,u-.05)],Color("#50160b"))
		for end:float in [-1.,1.]:
			var v:=end*(d+.06)
			face(st,[Vector3(edge,h-.03,v),Vector3(0,h+.36,v),Vector3(0,h+.29,v),Vector3(edge,h-.1,v)],Color("#fff68a"))

func make_icon(kind:String)->ArrayMesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var color:Color=COLORS[kind]
	var shadow:=Color("#213133")
	if kind=="flag":
		rectangle(st,-.10,-.58,.08,.54,shadow)
		rectangle(st,-.055,-.52,.035,.49,color,.006)
		polygon(st,[Vector2(.01,-.54),Vector2(.59,-.34),Vector2(.01,-.08)],shadow)
		polygon(st,[Vector2(.035,-.48),Vector2(.48,-.34),Vector2(.035,-.15)],color,.006)
		rectangle(st,-.30,.42,.26,.56,shadow)
		rectangle(st,-.23,.46,.20,.51,color,.006)
	elif kind=="mine":
		polygon(st,[Vector2(0,-.58),Vector2(.58,0),Vector2(0,.58),Vector2(-.58,0)],shadow)
		polygon(st,[Vector2(0,-.47),Vector2(.47,0),Vector2(0,.47),Vector2(-.47,0)],color,.006)
		# Pick on a diamond: distinct from the ordinary house silhouettes.
		polygon(st,[Vector2(-.29,.29),Vector2(-.19,.38),Vector2(.22,-.23),Vector2(.12,-.32)],shadow,.012)
		polygon(st,[Vector2(-.39,-.18),Vector2(-.08,-.42),Vector2(.30,-.31),Vector2(.36,-.16),Vector2(.04,-.23),Vector2(-.30,-.09)],shadow,.012)
	else:
		miniature(st,kind)
	var mat:=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo=true
	mat.vertex_color_is_srgb=true
	mat.disable_fog=true
	var mesh:=st.commit()
	mesh.surface_set_material(0,mat)
	return mesh

# Current new road is dirt, with exactly one road carrier. Estimate uses the
# actual faction dirt-speed from transport_speed, in game seconds per hex edge.
func road_tooltip()->String:
	if game==null or game.selection!="road":return ""
	var path:Array=game.road_path
	if path.is_empty():return "Weg: Startflagge anklicken"
	var n:=maxi(0,path.size()-1)
	var speed:float=game.sim.transport_speed({"paved":false,"animal_id":0})
	var text:="Weg: %d Kanten · %.1f s Laufzeit (Träger)"%[n,float(n)/speed]
	var tail:Array=game.road_preview_to(game.last_hover)
	if not tail.is_empty():
		var total:=n+tail.size()-1
		text+="\nVorschau: %d Kanten · %.1f s"%[total,float(total)/speed]
	return text

func valid_next(p:Vector2i)->bool:
	var path:Array=game.road_path
	var sim=game.sim
	if game.selection!="road" or path.is_empty() or path.has(p) or not sim.tiles.has(p):return false
	var last:Vector2i=path.back()
	if Hex.distance(last,p)!=1 or not sim.owned(p) or not sim.tiles[p].seen:return false
	if sim.tiles[p].water or sim.tiles[p].trees>0 or sim.tiles[p].ore!="" or sim.occupied.has(p) or sim.road_cells.has(p) or sim.foreign_occupied(p):return false
	return absf(float(sim.tiles[p].height)-float(sim.tiles[last].height))<=float(sim.build_rules.road.max_slope)

const RoadSurface=preload("res://road_surface.gd")
var preview_key:=""
func update_preview():
	if game.selection!="road" or game.road_path.is_empty():
		preview_mesh.hide()
		preview_key=""
		return
	var tail:Array=game.road_preview_to(game.last_hover)
	var path:Array=game.road_path.duplicate()
	if tail.size()>1:path.append_array(tail.slice(1))
	if path.size()<2:
		preview_mesh.hide()
		preview_key=""
		return
	var key:="%s/%s/%s"%[game.sim.get_instance_id(),game.sim.terrain_epoch,hash(path)]
	preview_mesh.show()
	if key==preview_key:return
	preview_key=key
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(1,path.size()):
		var a:=Hex.world(path[i-1])
		var b:=Hex.world(path[i])
		var dir:=(b-a).normalized()
		RoadSurface.patch(game.landscape,st,a+dir*.09,b-dir*.09,8,true)
	for cell in path:RoadSurface.joint(game.landscape,st,Hex.world(cell))
	preview_mesh.mesh=st.commit()
	if preview_mesh.material_override==null:
		var mat:=ShaderMaterial.new()
		mat.shader=preload("res://road.gdshader")
		preview_mesh.material_override=mat

func update_tooltip():
	var rect:Rect2=game.get_viewport().get_visible_rect()
	var details:=road_tooltip()
	var legend:="Bauplätze: Haus · Turmhaus · Schloss\nRosa Bergbau · Gelb Flagge · aktuelle Drehung"
	if limited:legend+=" · näher zoomen für alle"
	tooltip.text=details+"\n"+legend if details!="" else legend
	tooltip.reset_size()
	tooltip.position=Vector2(clampf(rect.end.x-tooltip.size.x-285.,8.,rect.end.x-8.),108.)
	tooltip.show()
