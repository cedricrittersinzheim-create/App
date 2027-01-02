extends Node3D
const Hex=preload("res://hex_grid.gd")
const LoadAnimal=preload("res://load_animal.gd")
const Sim = preload("res://simulation.gd")
var sim = Sim.new()
const AIController=preload("res://ai_controller.gd")
const AIVisual=preload("res://ai_visual.gd")
var rival_controller=AIController.new()
var rival_visual:Node3D
var ai_choice:OptionButton
var build_overlay:Node3D
const JobVisual=preload("res://job_visual.gd")
var job_visual:Node3D
var ai_job_visual:Node3D
var menu_m7:CanvasLayer
var hud_m8:Node
var audio_controller:Node
var base_ui_layer:CanvasLayer
var rescue_target:=-1
var inspect_building:=-1
var road_preview_key:=""
var road_preview_cache:Array=[]
const Landscape = preload("res://landscape.gd")
var landscape = Landscape.new()
const Weather = preload("res://weather.gd")
const Worker = preload("res://worker.gd")
var weather=Weather.new()
var weather_label:Label
var weather_choice:OptionButton
var weather_mats:Array[ShaderMaterial]=[]
var flags_visual:Array[Node3D]=[]
var mill_visuals:Dictionary={}
var mill_angles:Dictionary={}
const MillSails=preload("res://windmill_sails.gd")
const DETAIL_DIMS={"hq":Vector2(6.089,4.98),"bakery":Vector2(4.986,4.625),"mill":Vector2(4.116,3.923),"sawmill":Vector2(5.605,4.71)}
var target_zoom:=34.
var zoom_anchor:=Vector2.ZERO
var zoom_anchor_active:=false
var last_scroll_ms:=-10000
var last_scroll_type:=""
var last_scroll_dir:=0
var last_scroll_pos:=Vector2.ZERO
var zoom_in_button:Button
var zoom_out_button:Button

var camera: Camera3D
var world: Node3D
var objects: Node3D
var carriers: Node3D
var goods_layer:Node3D
const Wares=preload("res://wares.gd")
var flag_goods:MultiMeshInstance3D
var previous_logistics_revision:=-1
var inspect_flag:=Vector2i(-999,-999)
var inspect_road:=-1
var resource_colors:Dictionary={"wood":Color("#755333"),"boards":Color("#c79b61"),"stone":Color("#a7aaa4"),"clay":Color("#b97949"),"brick":Color("#aa5035"),"grain":Color("#dcbc51"),"flour":Color("#e6d3ac"),"fish":Color("#6bacc0"),"iron":Color("#b0a9a0"),"coal":Color("#393c42"),"bars":Color("#aeb6ba"),"water":Color("#599db9"),"pretzel":Color("#c6893e"),"soldier":Color("#c3b39c"),"fixture":Color("#e5b34f")}
var marker: Node3D
var terrain: Node3D
var catalogue_box: OptionButton
var culture_box: OptionButton
var size_box: OptionButton
var seed_box: SpinBox
var stock_label: Label
var status: Label
var info: Label
var focus := Vector3.ZERO
var yaw := deg_to_rad(38.0)
var zoom := 34.0
var rotation_index := 0
var attack_source:=-1
var held_cell:=Vector2i(-1,-1)
var attack_cell:=Vector2i(-1,-1)
var military_visuals:Dictionary={}
var enemy_visuals:Dictionary={}
var troop_limit:=0
var auto_split_roads:=false
var selection := "inspect"
var road_path: Array = []
var previous_revision := -1
var previous_terrain_epoch:=-1
var previous_decor_epoch:=-1
var decor_refresh_count:=0
var previous_terrain_density:=-1
var terrain_build_count:=0
var structure_cache:Dictionary={}
var carrier_cache:Dictionary={}
var static_cache:Dictionary={}
var static_rebuild_count:=0
var performance_label:Label
var performance_clock:=0.0
var current_speed := 1.0
var accumulator := 0.0
var asset_cache := {}
const M8Buildings=preload("res://m8_buildings.gd")
var m8_buildings=M8Buildings.new()
var last_hover := Vector2i(-200,-200)
var names := {"alpine":"Alpenbund","highland":"Hochlandclans","river":"Flussreich"}
var base_colors := {"alpine":Color("#b16e3d"),"highland":Color("#706d60"),"river":Color("#c79d62")}

var council
const PlayerAvatar=preload("res://player_avatar.gd")
var player_avatar:Node3D
func _notification(what):
	if what==NOTIFICATION_WM_CLOSE_REQUEST and is_inside_tree():
		if is_instance_valid(menu_m7) and is_instance_valid(menu_m7.front):
			menu_m7.front.shutdown_game()
		else:get_tree().quit()

func _ready():
	get_tree().auto_accept_quit=false
	get_window().title="Drei Reiche · Werkstatt"
	if "--probe" in OS.get_cmdline_user_args():call_deferred("open_trial")
	if "--coast" in OS.get_cmdline_user_args():call_deferred("open_coast")
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#bfcac3")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color("#d8e3dc")
	env.ambient_light_sky_contribution = 0.65
	env.ambient_light_energy = 0.72
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.06
	env.tonemap_white = 6.0
	var we := WorldEnvironment.new()
	we.environment=env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-43,-58,0)
	sun.light_energy=1.65
	sun.light_color=Color("#ffe3b5")
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_blend_splits=true
	sun.directional_shadow_split_1=0.12
	sun.directional_shadow_split_2=0.28
	sun.directional_shadow_split_3=0.55
	sun.shadow_bias=0.03
	sun.shadow_normal_bias=1.25
	sun.shadow_blur=1.65
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=95
	add_child(sun)
	add_child(weather)
	weather.setup(env,sun)
	camera=Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=zoom
	camera.far=500
	camera.current=true
	add_child(camera)
	build_ui()
	reset_world("alpine",2026,64)
	build_overlay=preload("res://build_overlay.gd").new()
	add_child(build_overlay)
	build_overlay.setup(self)
	menu_m7=preload("res://menu_m7.gd").new()
	add_child(menu_m7)
	menu_m7.setup(self,DisplayServer.get_name()!="headless")
	hud_m8=preload("res://hud_m8.gd").new();add_child(hud_m8);hud_m8.setup(self)
	audio_controller=preload("res://spatial_sfx.gd").new();audio_controller.setup(self)
	menu_m7.audio_changed.connect(audio_controller.set_sfx)
	audio_controller.set_sfx(menu_m7.sfx_enabled,menu_m7.sfx_volume)
	council=preload("res://council.gd").new()
	add_child(council)
	council.setup(self)
	setup_performance_meter()
	if "--export-landscape" in OS.get_cmdline_user_args():
		set_process(false)
		for c in (["alpine"] if "--congested" in OS.get_cmdline_user_args() else ["alpine","highland","river"]):
			reset_world(c,2026,64)
			var suffix:String="congested" if "--congested" in OS.get_cmdline_user_args() else c
			var snap=JSON.parse_string(FileAccess.get_file_as_string("res://snapshot-"+suffix+".json"))
			sim.start=Vector2i(snap.start[0],snap.start[1])
			if snap.get("ai_preview",false):sim.enemy_posts.clear()
			for t in snap.tiles:
				var q:=Vector2i(t.p[0],t.p[1])
				var tile:Dictionary=t.duplicate()
				tile.erase("p")
				sim.tiles[q]=tile
			sim.occupied.clear()
			sim.flags.clear()
			sim.road_cells.clear()
			sim.buildings.clear()
			sim.roads.clear()
			for b in snap.buildings:
				var item:Dictionary=b.duplicate()
				item.p=Vector2i(b.p[0],b.p[1])
				item.size=Vector2i(b.size[0],b.size[1])
				item.flag=Vector2i(b.flag[0],b.flag[1])
				item.rot=int(b.rot)
				sim.buildings[int(b.id)]=item
				if int(b.id)==1:sim.hq_flag=item.flag
				for q in sim.building_cells(item):sim.occupied[q]=item.id
			for f in snap.flags:
				var p:=Vector2i(f.p[0],f.p[1])
				sim.flags[p]=f.goods
				sim.reserved[p]=int(f.get("reserved",0))
			for r in snap.roads:
				var path:Array=[]
				for cell in r.path:
					var q:=Vector2i(cell[0],cell[1])
					path.append(q)
					sim.road_cells[q]=true
				var road:=sim.new_road(path)
				road.t=r.t;road.cargo=r.cargo;road.paved=r.get("paved",false);road.uses=r.get("uses",0)
				road.dir=r.get("dir",1);road.animal_id=r.get("animal_id",0);road.state=r.get("state","moving")
				sim.roads.append(road)
			rebuild()
			assert(landscape.ground_vertex_count(terrain)==64*64*18)
			assert(carriers.get_child_count()==sim.roads.size())
			assert(objects.get_child_count()>=sim.buildings.size())
			for q in sim.occupied:
				assert(is_finite(landscape.sample(q.x,q.y)))
			print("SNAPSHOT_SCENE_PASS ",c," buildings=",sim.buildings.size()," roads=",sim.roads.size())
			for i in range(carriers.get_child_count()):
				animate_carrier(i,.1,0.)
				assert(carriers.get_child(i).legs.size()==2)
			assert(flags_visual.size()==sim.flags.size())
			var shape_data:Array=[]
			for person in carriers.get_children():collect_actor_meshes(person,shape_data)
			for person in objects.get_children():
				if str(person.name).begins_with("Profession_"):collect_actor_meshes(person,shape_data)
			var af:=FileAccess.open("res://actors-"+suffix+".json",FileAccess.WRITE)
			af.store_string(JSON.stringify(shape_data))
			var gf:=FileAccess.open("res://goods-"+suffix+".json",FileAccess.WRITE)
			gf.store_string(JSON.stringify(goods_records()))
			for mode in range(3):
				weather.set_mode(mode)
				for k in range(12):update_weather(.4)
				assert(is_finite(weather.light_energy))
				var f:=FileAccess.open("res://weather-"+suffix+"-"+str(mode)+".json",FileAccess.WRITE)
				f.store_string(JSON.stringify(weather.snapshot()))
			print("WEATHER_WORKERS_PASS ",c," states=3 carriers=",carriers.get_child_count())
			landscape.export_geometry("res://geometry-"+suffix+".json")
			var meshes:Dictionary={}
			for name in ["DirtRoads","PavedRoads","TerritoryBorder"]:
				var obj=objects.get_node_or_null(name)
				if obj==null:continue
				var verts:Array=[]
				for v in obj.mesh.get_faces():verts.append([v.x,v.y,v.z])
				meshes[name]=verts
			var file:=FileAccess.open("res://geometry-roads-"+suffix+".json",FileAccess.WRITE)
			file.store_string(JSON.stringify(meshes))
			if c=="alpine" and suffix!="congested":
				selection="farm"
				rotation_index=0
				var markers:Array=[]
				var valid:=Vector2i(-999,-999)
				var invalid:=Vector2i(-999,-999)
				for candidate in Hex.range_cells(sim.start,8):
					var reason:String=sim.placement("farm",candidate,0)
					if reason=="" and valid.x<0:valid=candidate
					if reason=="Belegt" and sim.road_cells.has(candidate) and invalid.x<0:invalid=candidate
				for p in [valid,invalid]:
					if p.x<0:continue
					last_hover=Vector2i(-999,-999)
					hover(p)
					var geometry:Array=[]
					for node in marker.get_children():
						if not node is MeshInstance3D:continue
						var verts:Array=[]
						for v in node.mesh.get_faces():verts.append([v.x,v.y,v.z])
						geometry.append({"vertices":verts,"color":node.material_override.albedo_color.to_html(false)})
					markers.append({"anchor":[p.x,p.y],"reason":sim.placement("farm",p,0),"class":sim.build_class("farm"),"meshes":geometry})
				var preview:=FileAccess.open("res://preview-hex.json",FileAccess.WRITE)
				preview.store_string(JSON.stringify(markers))
		print("LANDSCAPE_EXPORT_OK")
		get_tree().quit()
		return
	if "--smoke-test" in OS.get_cmdline_user_args():
		await get_tree().process_frame
		assert(sim.buildings.size()==1)
		assert(terrain.get_child_count()>0)
		print("NATIVE_SCENE_OK ",sim.tiles.size()," tiles")
		for c in ["highland","river"]:
			reset_world(c,2026,128)
			await get_tree().process_frame
			assert(sim.tiles.size()==16384)
			assert(objects.get_child_count()>0)
			print("NATIVE_SCENE_OK ",c," ",sim.tiles.size()," tiles")
		set_process(false)
		if is_instance_valid(audio_controller):audio_controller.shutdown()
		await get_tree().create_timer(.2).timeout
		get_tree().quit()

func button(parent: Node,label: String,cb: Callable):
	var b:=Button.new()
	b.text=label
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

func build_ui():
	var layer:=CanvasLayer.new()
	base_ui_layer=layer
	add_child(layer)
	var panel:=PanelContainer.new()
	panel.position=Vector2(12,12)
	var style:=StyleBoxFlat.new()
	style.bg_color=Color("#142620e8")
	style.border_color=Color("#9a895a")
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left=12
	style.content_margin_right=12
	style.content_margin_top=8
	style.content_margin_bottom=8
	panel.add_theme_stylebox_override("panel",style)
	layer.add_child(panel)
	var col:=VBoxContainer.new()
	panel.add_child(col)
	var title:=Label.new()
	title.text="DREI REICHE  |  Werkstatt"
	title.add_theme_color_override("font_color",Color("#dec691"))
	title.add_theme_font_size_override("font_size",24)
	col.add_child(title)
	var row:=HBoxContainer.new()
	col.add_child(row)
	culture_box=OptionButton.new()
	for c in names: culture_box.add_item(names[c])
	row.add_child(culture_box)
	size_box=OptionButton.new()
	for n in [64,128,256]:size_box.add_item(str(n)+" × "+str(n))
	row.add_child(size_box)
	seed_box=SpinBox.new()
	seed_box.min_value=1
	seed_box.max_value=999999
	seed_box.value=2026
	row.add_child(seed_box)
	button(row,"Neue Welt",func(): reset_world(names.keys()[culture_box.selected],int(seed_box.value),[64,128,256][size_box.selected],true,["","easy","normal","hard"][ai_choice.selected]))
	ai_choice=OptionButton.new()
	for label in ["Ohne KI","KI leicht","KI normal","KI schwer"]:ai_choice.add_item(label)
	col.add_child(ai_choice)
	stock_label=Label.new()
	col.add_child(stock_label)
	catalogue_box=OptionButton.new()
	catalogue_box.custom_minimum_size.x=270
	col.add_child(catalogue_box)
	catalogue_box.item_selected.connect(func(i): selection=str(catalogue_box.get_item_metadata(i));road_path.clear();last_hover=Vector2i(-200,-200);info.text=describe(selection))
	var controls:=HBoxContainer.new()
	col.add_child(controls)
	button(controls,"Angriff",func(): selection="attack";attack_source=-1;road_path.clear();status.text="Feindliches Wachgebäude wählen";info.text="Ziel anklicken und dort den Angriff bestätigen.")
	button(controls,"Auswahl",cancel_tool)
	button(controls,"Flagge",func(): selection="flag";road_path.clear())
	button(controls,"Weg",func(): selection="road";road_path.clear())
	button(controls,"Drehen T",func(): rotation_index=(rotation_index+1)%6;last_hover=Vector2i(-200,-200))
	var zoom_row:=HBoxContainer.new()
	col.add_child(zoom_row)
	zoom_in_button=button(zoom_row,"Zoom +",func():zoom_at(get_viewport().get_visible_rect().get_center(),.86))
	zoom_out_button=button(zoom_row,"Zoom −",func():zoom_at(get_viewport().get_visible_rect().get_center(),1.16))
	var zoom_hint:=Label.new()
	zoom_hint.text="Trackpad: Spreizen / 2 Finger"
	zoom_hint.add_theme_font_size_override("font_size",12)
	zoom_row.add_child(zoom_hint)
	var speed:=HBoxContainer.new()
	col.add_child(speed)
	for n in [0,1,2,3]:
		button(speed,["Pause","1×","2×","3×"][[0,1,2,3].find(n)],func(): current_speed=n)
	var weather_row:=HBoxContainer.new()
	col.add_child(weather_row)
	weather_choice=OptionButton.new()
	for w in weather.LABELS:weather_choice.add_item(w)
	weather_choice.item_selected.connect(func(i):weather.set_mode(i))
	weather_row.add_child(weather_choice)
	button(weather_row,"+3 Std.",func():weather.jump_hour())
	button(weather_row,"Effekte",func():weather.effects=not weather.effects)
	weather_label=Label.new()
	col.add_child(weather_label)
	var nature_row:=HBoxContainer.new()
	col.add_child(nature_row)
	var nature_choice:=OptionButton.new()
	for name in ["Natur: sparsam","Natur: normal","Natur: dicht"]:nature_choice.add_item(name)
	nature_choice.select(landscape.density)
	nature_choice.item_selected.connect(func(i):landscape.density=i;rebuild())
	nature_row.add_child(nature_choice)
	var saves:=HBoxContainer.new()
	col.add_child(saves)
	button(saves,"Speichern",func(): status.text="Spielstand gespeichert" if save_current_world() else "Speichern fehlgeschlagen")
	button(saves,"Laden",func():load_saved_world())
	status=Label.new()
	status.text="Wähle ein Gebäude oder baue einen Weg."
	col.add_child(status)
	info=Label.new()
	info.custom_minimum_size.x=300
	info.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	col.add_child(info)
	var help:=Label.new()
	help.text="WASD: Kamera · Q/E: Drehen\nZoom: 2 Finger, Spreizen, + / − oder Rad\nWeg: Start- und Zielflagge / freie Wegpunkte\nShift bei Ziel: alle 4 Kanten Zusatzflagge\nT: Drehen · Esc: Weg abbrechen\nP: Produktion pausieren · M: Menü"
	help.add_theme_font_size_override("font_size",12)
	col.add_child(help)

func describe(id: String) -> String:
	if not sim.catalogue.has(id):return ""
	var d:Dictionary=sim.catalogue[id]
	return "%s\nKosten %s\nEin: %s · Aus: %s\n%s"%[d.name,str(d.cost),str(d.input),str(d.output),d.description]+"\nBeruf: %s · Werkzeug: %s · Leistung %s%%\nLager %s je Ware"%[d.get("profession","—"),d.get("tool","—"),d.get("productivity",100),d.get("storage",0)]

var views:Dictionary={}
func bookmark(slot:int,save:bool):
	if save:
		views[slot]=[focus,target_zoom,yaw]
		status.text="Kameraposition %d gespeichert"%slot
	elif views.has(slot):
		stop_pan()
		zoom_anchor_active=false
		focus=views[slot][0]
		zoom=views[slot][1]
		target_zoom=zoom
		yaw=views[slot][2]
		update_camera()
	else:status.text="Umschalt + F%d speichert diesen Blickwinkel"%(slot+4)

func is_network_game()->bool:
	return is_instance_valid(menu_m7) and is_instance_valid(menu_m7.front) and is_instance_valid(menu_m7.front.network) and menu_m7.front.network.peer!=null

func is_walk_mode()->bool:
	return is_instance_valid(player_avatar) and player_avatar.active

func toggle_walk_mode():
	if is_walk_mode():
		player_avatar.exit()
		status.text="Übersichtskamera aktiv"
		if is_instance_valid(hud_m8):hud_m8.next_update=0.
		return
	if is_network_game():
		status.text="Dorfrundgang ist im Netzwerkspiel deaktiviert"
		return
	if not is_instance_valid(player_avatar):return
	cancel_tool()
	if player_avatar.enter():
		status.text="Dorfrundgang aktiv · E Interagieren · F Übersicht"
		if is_instance_valid(hud_m8):
			hud_m8.close_popups()
			hud_m8.next_update=0.

func reset_world(c:String,s:int,n:int,initialize:bool=true,ai_level:String="",origin:=Vector2i(-1,-1)):
	if is_walk_mode():player_avatar.exit()
	accumulator=0.0
	views.clear()
	stop_pan()
	chapter_time=0.
	removal_key=""
	notice_end=0
	if is_instance_valid(audio_controller):audio_controller.reset_world()
	mill_visuals.clear()
	mill_angles.clear()
	structure_cache.clear();carrier_cache.clear();static_cache.clear();previous_terrain_epoch=-1
	if world!=null:
		remove_child(world)
		world.queue_free()
	world=Node3D.new()
	add_child(world)
	if DisplayServer.get_name()!="headless":
		var life=preload("res://village_life.gd").new()
		world.add_child(life)
		life.setup(self)
	terrain=Node3D.new()
	objects=Node3D.new()
	carriers=Node3D.new()
	goods_layer=Node3D.new()
	marker=Node3D.new()
	for node in [terrain,objects,carriers,marker,goods_layer]:world.add_child(node)
	previous_logistics_revision=-1
	inspect_flag=Vector2i(-999,-999)
	inspect_road=-1
	if is_instance_valid(rival_visual):
		remove_child(rival_visual);rival_visual.queue_free();rival_visual=null
	for node in [job_visual,ai_job_visual]:
		if is_instance_valid(node):remove_child(node);node.queue_free()
	job_visual=null;ai_job_visual=null
	if initialize:
		rival_controller=AIController.new()
		sim.setup(c,s,n,origin)
		if ai_level!="":rival_controller.setup(sim,ai_level)
	ai_choice.select(["","easy","normal","hard"].find(rival_controller.difficulty if rival_controller.active else ""))
	focus=Vector3(Hex.world(sim.start).x,0,Hex.world(sim.start).y)
	zoom=34
	target_zoom=34
	zoom_anchor_active=false
	selection="inspect"
	held_cell=Vector2i(-1,-1)
	attack_cell=Vector2i(-1,-1)
	attack_source=-1
	rescue_target=-1
	inspect_building=-1
	last_hover=Vector2i(-200,-200)
	road_path.clear()
	catalogue_box.clear()
	catalogue_box.add_item("Gebäude auswählen")
	catalogue_box.set_item_metadata(0,"inspect")
	for id in sim.catalogue:
		if id=="hq":continue
		var d:Dictionary=sim.catalogue[id]
		catalogue_box.add_item(d.name+(" [geplant]" if not d.enabled else ""))
		var i:=catalogue_box.item_count-1
		catalogue_box.set_item_metadata(i,id)
		catalogue_box.set_item_disabled(i,not d.enabled)
	culture_box.select(names.keys().find(sim.culture))
	size_box.select([64,128,256].find(sim.size))
	seed_box.value=sim.seed_value
	previous_revision=-1
	info.text=""
	if is_instance_valid(hud_m8):
		hud_m8.close_gallery()
		hud_m8.next_update=0.
		hud_m8.route_button.hide()
		hud_m8.production_button.hide()
	rebuild()
	update_camera()
	player_avatar=PlayerAvatar.new()
	world.add_child(player_avatar)
	player_avatar.setup(self,sim,landscape)
	job_visual=JobVisual.new();job_visual.setup(self,sim,false)
	if rival_controller.active:
		rival_visual=AIVisual.new()
		rival_visual.setup(self,rival_controller.ai,rival_controller)
		ai_job_visual=JobVisual.new();ai_job_visual.setup(self,rival_controller.ai,true)

func save_current_world(path:String="user://drei_reiche_m8_visual.save")->bool:
	var avatar_parcel:Dictionary={}
	var avatar_pickup:=Vector2i(-1,-1)
	if is_walk_mode() and not player_avatar.carried_parcel.is_empty():
		avatar_parcel=player_avatar.carried_parcel.duplicate(true)
		avatar_pickup=player_avatar.pickup_flag
	return sim.save_game(path,{"weather_mode":weather.mode,"hour":weather.hour,"elapsed":weather.elapsed,"strength":weather.strength,"rain":weather.rain,"wetness":weather.wetness,"cloud":weather.cloud,"effects":weather.effects,"camera_focus":focus,"yaw":yaw,"zoom":zoom,"opponent":rival_controller.state(),"menu_m7":menu_m7.state() if is_instance_valid(menu_m7) else {},"avatar_parcel":avatar_parcel,"avatar_pickup_flag":avatar_pickup})

func load_saved_world(path:String=""):
	if path=="":
		var primary:="user://drei_reiche_m8_visual.save"
		var auto:="user://slot0.save"
		var has_p:=FileAccess.file_exists(primary)
		var has_a:=FileAccess.file_exists(auto)
		if has_a and (not has_p or FileAccess.get_modified_time(auto)>FileAccess.get_modified_time(primary)):path=auto
		else:path=primary
	var loaded=Sim.new()
	if not loaded.load_game(path):
		status.text="Kein gültiger Spielstand gefunden"
		return
	views.clear()
	sim=loaded
	rival_controller=AIController.new()
	rival_controller.restore(sim,sim.saved_extras.get("opponent",{}))
	reset_world(sim.culture,sim.seed_value,sim.size,false)
	var extra:Dictionary=sim.saved_extras
	var saved_parcel:Variant=extra.get("avatar_parcel",{})
	if saved_parcel is Dictionary and not saved_parcel.is_empty():
		var saved_pickup:Vector2i=extra.get("avatar_pickup_flag",sim.hq_flag)
		sim.player_return_parcel(saved_parcel.duplicate(true),saved_pickup,sim.start)
	weather.set_mode(int(extra.get("weather_mode",0)))
	weather_choice.select(weather.mode)
	weather.hour=float(extra.get("hour",9.5))
	weather.elapsed=float(extra.get("elapsed",0.))
	weather.strength=float(extra.get("strength",.32))
	weather.rain=float(extra.get("rain",0.))
	weather.wetness=float(extra.get("wetness",weather.rain))
	weather.cloud=float(extra.get("cloud",.16))
	weather.effects=bool(extra.get("effects",true))
	focus=extra.get("camera_focus",focus)
	yaw=float(extra.get("yaw",yaw))
	zoom=float(extra.get("zoom",34.))
	target_zoom=zoom
	zoom_anchor_active=false
	update_camera()
	update_weather(0.)
	status.text="Spielstand geladen"
	if is_instance_valid(menu_m7):menu_m7.restore(extra.get("menu_m7",{}))

func clear(node: Node):
	for child in node.get_children():node.remove_child(child);child.queue_free()

func mat(color: Color) -> StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.albedo_color=color
	m.roughness=0.92
	return m

func box(parent: Node3D,p:Vector3,s:Vector3,col:Color):
	var m:=MeshInstance3D.new()
	var b:=BoxMesh.new()
	b.size=s
	m.mesh=b
	m.material_override=mat(col)
	m.position=p
	parent.add_child(m)
	return m

func cone(parent:Node3D,p:Vector3,r:float,h:float,col:Color):
	var m:=MeshInstance3D.new()
	var b:=CylinderMesh.new()
	b.top_radius=0
	b.bottom_radius=r
	b.height=h
	b.radial_segments=7
	m.mesh=b
	m.material_override=mat(col)
	m.position=p
	parent.add_child(m)
	return m

func position_of(p:Vector2i)->Vector3:
	var q:=Hex.world(p)
	return Vector3(q.x,landscape.sample(q.x,q.y),q.y)

func batch(parent:Node3D,mesh:Mesh,positions:Array,colors:Array):
	if positions.is_empty():return
	var multi:=MultiMesh.new()
	multi.transform_format=MultiMesh.TRANSFORM_3D
	multi.use_colors=true
	multi.mesh=mesh
	multi.instance_count=positions.size()
	for i in range(positions.size()):
		multi.set_instance_transform(i,positions[i])
		multi.set_instance_color(i,colors[i])
	var node:=MultiMeshInstance3D.new()
	node.multimesh=multi
	node.material_override=mat(Color.WHITE)
	node.material_override.vertex_color_use_as_albedo=true
	parent.add_child(node)

const RoadSurface=preload("res://road_surface.gd")
func road_patch(strip:SurfaceTool,a:Vector2,b:Vector2,steps:int,irregular:bool=false):
	RoadSurface.patch(landscape,strip,a,b,steps,irregular)

func road_joint(strip:SurfaceTool,p:Vector2):
	RoadSurface.joint(landscape,strip,p)

var model_level:=1
func structure_signature(b:Dictionary)->int:
	var heights:Array=[]
	for q in sim.building_cells(b):heights.append(position_of(q).y)
	return hash([model_level,sim.has_rafters(b),b.has("fire"),b.type,b.p,b.rot,b.done,b.get("phase",0),b.get("phase_paid",false),b.get("builder",0),b.has("crew_path"),b.get("profession_tool",false),b.stock if not b.done else {},heights])

func rebuild(force_terrain:bool=true):
	for id in mill_visuals:
		if is_instance_valid(mill_visuals[id]):mill_angles[id]=mill_visuals[id].basis
	mill_visuals.clear()
	var dirty_terrain:bool=force_terrain or previous_terrain_epoch!=sim.terrain_epoch or previous_terrain_density!=landscape.density
	if dirty_terrain:
		clear(terrain)
		landscape.setup(sim)
		landscape.build(terrain)
		previous_terrain_epoch=sim.terrain_epoch
		previous_decor_epoch=sim.decor_epoch
		previous_terrain_density=landscape.density
		terrain_build_count+=1
	elif previous_decor_epoch!=sim.decor_epoch:
		landscape.refresh_decor(terrain)
		previous_decor_epoch=sim.decor_epoch
		decor_refresh_count+=1
	# Keep unchanged structures, rather than importing 200 models on each receipt.
	var keep:Dictionary={}
	var road_signature:Array=[]
	for r in sim.roads:road_signature.append([r.path,r.paved])
	var static_sig:int=hash([road_signature,sim.occupied.keys(),sim.flags.keys(),sim.terrain_epoch,sim.survey_epoch,rival_controller.ai.terrain_epoch if rival_controller.active else 0])
	var reuse_static:bool=not force_terrain and static_cache.get("sig",-1)==static_sig
	if reuse_static:
		for node in static_cache.nodes:
			if is_instance_valid(node):keep[node]=true
	if not force_terrain:
		for id in structure_cache.keys():
			if not sim.buildings.has(id) or structure_cache[id].sig!=structure_signature(sim.buildings[id]):structure_cache.erase(id);continue
			for node in structure_cache[id].nodes:
				if is_instance_valid(node):keep[node]=true
				if is_instance_valid(node) and node.has_meta("building_type"):
					var rotor=node.find_child("MillSails",true,false)
					if rotor!=null:mill_visuals[id]=rotor
	else:structure_cache.clear()
	for node in objects.get_children():
		if not keep.has(node):objects.remove_child(node);node.queue_free()
	if reuse_static:
		weather_mats.assign(static_cache.mats)
		flags_visual.assign(static_cache.flags)
	else:
		var first:int=objects.get_child_count()
		weather_mats.clear()
		flags_visual.clear()
		for p in landscape.revealed_cells:
			var t:Dictionary=sim.tiles[p]
			if t.known and t.ore!="" and t.seen and t.reserve>0 and not sim.occupied.has(p):
				Wares.sign(self,objects,position_of(p),t.ore)
		var road_cells_seen:Dictionary={}
		var strips: Array=[SurfaceTool.new(),SurfaceTool.new()]
		for strip in strips:strip.begin(Mesh.PRIMITIVE_TRIANGLES)
		for r in sim.roads:
			if r.get("ferry",false):continue
			var paved: int=1 if r.get("paved",false) else 0
			var road_strip: SurfaceTool=strips[paved]
			for p in r.path:
				road_cells_seen[p]=maxi(paved,road_cells_seen.get(p,0))
			for i in range(1,r.path.size()):
				var a:=Hex.world(r.path[i-1])
				var b:=Hex.world(r.path[i])
				var d:Vector2=(b-a).normalized()
				var off:=Vector2(-d.y,d.x)*.18
				var q1:=a+d*.09
				var q2:=b-d*.09
				road_patch(road_strip,q1,q2,8,paved==0)
		for p in road_cells_seen:
			road_joint(strips[road_cells_seen[p]],Hex.world(p))
		for i in range(2):
			var road_strip: SurfaceTool=strips[i]
			var mesh_data: ArrayMesh=road_strip.commit()
			if mesh_data==null or mesh_data.get_surface_count()==0:continue
			var mesh:=MeshInstance3D.new()
			mesh.name="PavedRoads" if i==1 else "DirtRoads"
			mesh.mesh=mesh_data
			var dirt:=ShaderMaterial.new()
			dirt.shader=preload("res://paved.gdshader") if i==1 else preload("res://road.gdshader")
			if i==1:
				dirt.set_shader_parameter("road_diff",preload("res://assets_m8/world/world_cobble_diff.jpg"))
				dirt.set_shader_parameter("road_nor",preload("res://assets_m8/world/world_cobble_nor.jpg"))
				dirt.set_shader_parameter("road_rough",preload("res://assets_m8/world/world_cobble_rough.jpg"))
			else:
				dirt.set_shader_parameter("road_diff",preload("res://assets_m8/world/world_gravel_diff.jpg"))
				dirt.set_shader_parameter("road_nor",preload("res://assets_m8/world/world_gravel_nor.jpg"))
				dirt.set_shader_parameter("road_rough",preload("res://assets_m8/world/world_gravel_rough.jpg"))
			mesh.material_override=dirt
			weather_mats.append(dirt)
			mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			objects.add_child(mesh)
		build_border_mesh()
		if not rival_controller.active:build_border_mesh(2)
		for p in sim.flags:
			var v:=position_of(p)
			box(objects,v+Vector3(0,.23,0),Vector3(.024,.46,.024),Color("#513722"))
			make_flag(v,p)
			if sim.buildings.values().any(func(site):return site.flag==p and site.get("captured",false)):
				flags_visual.back().get_meta("cloth").set_shader_parameter("fabric_color",Color("#b84039"))
		var static_nodes:Array=[]
		for i in range(first,objects.get_child_count()):static_nodes.append(objects.get_child(i))
		static_cache={"sig":static_sig,"nodes":static_nodes,"mats":weather_mats.duplicate(),"flags":flags_visual.duplicate()}
		static_rebuild_count+=1
	for b in sim.buildings.values():
		if not structure_cache.has(b.id):
			var before:int=objects.get_child_count()
			building_model(b)
			var nodes:Array=[]
			for i in range(before,objects.get_child_count()):nodes.append(objects.get_child(i))
			structure_cache[b.id]={"sig":structure_signature(b),"nodes":nodes}
		var under_attack:bool=rival_controller.active and rival_controller.battles.any(func(f):return rival_controller.battle_host(f)==sim and f.target==b.id)
		if not under_attack and b.get("captured",false) and rival_controller.active and rival_controller.ai.enemy_posts.has(b.p):
			for i in rival_controller.ai.enemy_posts[b.p].garrison.size():
				make_soldier(objects,position_of(b.flag)+Vector3(i*.22-.2,.03,.15),true)
		if not under_attack and b.get("occupied",false) and sim.military.garrisons.has(b.type):
			for i in range(0,b.get("garrison",[]).size()):
				make_soldier(objects,position_of(b.flag)+Vector3(i*.39-.65,.03,-.21),false)
	military_visuals.clear()
	enemy_visuals.clear()
	for e in sim.enemy_posts.values():
		if sim.tiles[e.p].seen and not (rival_controller.active and rival_controller.ai.occupied.has(e.p)):enemy_model(e)
	for battle in sim.battles:
		var actors:Array=[]
		for unit in battle.troops:actors.append(make_soldier(objects,Vector3.ZERO,false))
		military_visuals[battle.id]=actors
	for q in sim.saplings:
		var v:=position_of(q)
		box(objects,v+Vector3(0,.08,0),Vector3(.04,.16,.04),Color("#776245"))
		cone(objects,v+Vector3(0,.18,0),.09,.2,Color("#497b42"))
	var active_carriers:Dictionary={}
	for i in range(sim.roads.size()):
		var r:Dictionary=sim.roads[i]
		var id:int=r.carrier_id
		active_carriers[id]=true
		var person
		if carrier_cache.has(id) and is_instance_valid(carrier_cache[id]):person=carrier_cache[id]
		else:
			person=Worker.new()
			carriers.add_child(person)
			person.setup(sim.culture,base_colors[sim.culture])
			carrier_cache[id]=person
		if r.get("animal_id",0)>0 and person.get_node_or_null("LoadAnimal")==null:
			var animal=LoadAnimal.new()
			animal.name="LoadAnimal"
			person.add_child(animal)
			animal.position=Vector3(0,0,-.82)
			animal.setup(sim.culture,sim.transport_capacity(r)-1)
		carriers.move_child(person,i)
	for id in carrier_cache.keys():
		if not active_carriers.has(id):
			var person=carrier_cache[id]
			if is_instance_valid(person):carriers.remove_child(person);person.queue_free()
			carrier_cache.erase(id)
	refresh_goods()
	previous_revision=sim.revision

func goods_color(res:String)->Color:return resource_colors.get(res,Color("#c8ac83"))

func goods_records()->Array:
	var records:Array=[]
	for p in sim.flags:
		var base:=position_of(p)
		for i in range(sim.flags[p].size()):
			var parcel:Dictionary=sim.flags[p][i]
			var x:float=.10+(i%3)*.085
			var z:float=-.12+((i/3)%2)*.088
			var y:float=.045+(i/6)*.072
			var world_pos:=base+Vector3(x,y,z)
			world_pos.y=landscape.sample(world_pos.x,world_pos.z)+y
			records.append({"id":parcel.id,"res":parcel.res,"pos":[world_pos.x,world_pos.y,world_pos.z],"color":goods_color(parcel.res).to_html(false)})
	return records

func refresh_goods():
	clear(goods_layer)
	var batches:Dictionary={}
	flag_goods=null
	for record in goods_records():
		if not batches.has(record.res):batches[record.res]=[]
		batches[record.res].append(record)
	for res in batches:
		var records:Array=batches[res]
		var shape:=Wares.mesh(res)
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.mesh=shape if shape else BoxMesh.new()
		mm.instance_count=records.size()
		for i in records.size():
			var coords:Array=records[i].pos
			mm.set_instance_transform(i,Wares.pose(mm.mesh,Vector3(coords[0],coords[1],coords[2]),.088))
		flag_goods=MultiMeshInstance3D.new()
		flag_goods.name="PhysicalFlagParcels_"+str(res)
		flag_goods.multimesh=mm
		if not shape:
			var material:=StandardMaterial3D.new()
			material.albedo_color=goods_color(res)
			flag_goods.material_override=material
		goods_layer.add_child(flag_goods)
	previous_logistics_revision=sim.logistics_revision

func m8_visible(pos:Vector3)->bool:
	var delta:=Vector2(pos.x-focus.x,pos.z-focus.z)
	var viewport:=get_viewport().get_visible_rect().size
	var aspect:=maxf(1.,viewport.x/maxf(1.,viewport.y))
	return delta.length()<zoom*maxf(1.65,aspect)+8.

func animate_carrier(i:int,dt:float,subtick:float):
	var r:Dictionary=sim.roads[i]
	var moving:bool=r.state=="moving"
	var pos:float=clampf(r.t+(subtick*r.dir*sim.transport_speed(r)/float(r.path.size()-1) if moving else 0.),0.,1.)*(r.path.size()-1)
	var j:=mini(floori(pos),r.path.size()-2)
	var carrier_position:=position_of(r.path[j]).lerp(position_of(r.path[j+1]),pos-j)
	carrier_position.y=landscape.sample(carrier_position.x,carrier_position.z)+.016
	var dir:Vector3=(position_of(r.path[j+1])-position_of(r.path[j])).normalized()*r.dir
	var person=carriers.get_child(i)
	if r.get("ferry",false):
		person.hide()
		var ferry=person.get_meta("vessel") if person.has_meta("vessel") else null
		if not is_instance_valid(ferry):
			ferry=Node3D.new()
			world.add_child(ferry)
			person.set_meta("vessel",ferry)
			person.tree_exiting.connect(ferry.queue_free)
			box(ferry,Vector3.ZERO,Vector3(.34,.14,.76),Color("#744125"))
			box(ferry,Vector3(0,.35,0),Vector3(.04,.77,.04),Color("#60381b"))
			box(ferry,Vector3(0,.48,0),Vector3(.41,.36,.04),Color("#f8dea0"))
			box(ferry,Vector3(0,.12,.19),Vector3(.2,.16,.2),Color("#cf8e3f"))
		ferry.get_child(3).visible=not r.cargo.is_empty()
		var water_pos:float=clampf(pos,1.,r.path.size()-2.)
		var step:=int(water_pos)
		ferry.position=position_of(r.path[step]).lerp(position_of(r.path[step+1]),water_pos-step)
		ferry.position.y=.12
		ferry.rotation.y=atan2(dir.x,dir.z)
		return
	if r.has("approach"):
		var steps:Array=r.approach
		if steps.is_empty():
			person.hide()
			return
		var progress:float=minf(r.walked+subtick*float(sim.rules.dirt_speed),steps.size()-1)
		var k:=mini(floori(progress),steps.size()-2)
		var a:=position_of(steps[k])
		var b:=position_of(steps[k+1])
		var target:=a.lerp(b,progress-k)
		target.y=landscape.sample(target.x,target.z)+.016
		person.visible=m8_visible(target)
		person.animate(target,b-a,dt,current_speed,false)
		return
	person.visible=m8_visible(carrier_position)
	if not person.visible:
		person.position=carrier_position
		return
	var speed:float=current_speed*sim.transport_speed(r)/float(sim.rules.dirt_speed) if moving else 0.
	person.animate(carrier_position,dir,dt,speed,not r.cargo.is_empty())
	var loaded:bool=not r.cargo.is_empty()
	Wares.carry(person,r.cargo[0].res if loaded else "")
	if person.get_meta("previous_load",loaded)!=loaded:
		var old=person.get_meta("exchange",null) if person.has_meta("exchange") else null
		if old and old.is_valid():old.kill()
		var exchange:=person.create_tween()
		person.set_meta("exchange",exchange)
		person.cargo.position=Vector3(0,-.08,.27) if loaded else Vector3(0,.13,.14)
		exchange.tween_property(person.cargo,"position",Vector3(0,.13,.14),.28).set_trans(Tween.TRANS_SINE)
	person.set_meta("previous_load",loaded)
	if r.cargo.size()>0:
		# Carrier displays its one unit. Animal displays only the additional units.
		for child in person.cargo.get_children():
			if child is MeshInstance3D:child.material_override.albedo_color=goods_color(r.cargo[0].res)
	var animal=person.get_node_or_null("LoadAnimal")
	if animal!=null:
		var extra:Array=[]
		for n in range(1,r.cargo.size()):extra.append(goods_color(r.cargo[n].res))
		animal.position.y=(landscape.sample(animal.global_position.x,animal.global_position.z)-person.global_position.y+.016)/maxf(person.scale.y,0.01)
		animal.update_load(extra,dt,speed,r.cargo)

func inspect_logistics():
	if sim.flags.has(inspect_flag):
		var f:Dictionary=sim.flag_status(inspect_flag)
		var contents:Dictionary={}
		for p in sim.flags[inspect_flag]:contents[p.res]=int(contents.get(p.res,0))+1
		info.text="Flagge · %d/%d Waren · %d reserviert\n%s"%[f.waiting,f.capacity,f.reserved,str(contents)]
		if f.full:info.text+="\nRot · Voll, Träger warten"
		elif inspect_flag!=sim.hq_flag and sim.route(sim.hq_flag,inspect_flag).is_empty():info.text+="\nGold · Weg zum Haupthaus fehlt"
		else:info.text+="\nMit dem Haupthaus verbunden"
	elif inspect_road>=0 and inspect_road<sim.roads.size():
		var r:Dictionary=sim.roads[inspect_road]
		info.text=("Pflasterweg" if r.paved else "Trampelpfad")+"\nTransportierte Einzelwaren: "+str(r.uses)+"\nTräger #"+str(r.carrier_id)+" · "+str(r.cargo.size())+"/"+str(sim.transport_capacity(r))+" Ware(n)"+("\nLasttier #"+str(r.animal_id) if r.animal_id>0 else "")+"\n"+(r.wait_reason if r.wait_reason!="" else {"idle":"wartet","moving":"unterwegs","waiting_departure":"Rückstau","waiting_arrival":"Entladung wartet"}.get(r.state,r.state))

func collect_actor_meshes(node:Node,records:Array):
	if node is Node3D and not node.visible:return
	if node is MeshInstance3D:
		var t:Transform3D=node.global_transform
		var m:StandardMaterial3D=node.get_active_material(0) as StandardMaterial3D
		records.append({"kind":"sphere" if node.mesh is SphereMesh else "box","origin":[t.origin.x,t.origin.y,t.origin.z],"basis":[[t.basis.x.x,t.basis.x.y,t.basis.x.z],[t.basis.y.x,t.basis.y.y,t.basis.y.z],[t.basis.z.x,t.basis.z.y,t.basis.z.z]],"color":m.albedo_color.to_html(false) if m else "ffffff"})
	for child in node.get_children():collect_actor_meshes(child,records)

func make_flag(p:Vector3,cell:Vector2i):
	var pivot:=Node3D.new()
	pivot.position=p+Vector3(0,.36,0)
	objects.add_child(pivot)
	flags_visual.append(pivot)
	pivot.set_meta("cell",cell)
	pivot.set_meta("linked",cell==sim.hq_flag or not sim.route(sim.hq_flag,cell).is_empty())
	var finial=box(objects,p+Vector3(0,.48,0),Vector3(.042,.042,.042),Color("#c9a24b"))
	finial.rotation.z=PI*.25
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(12):
		for j in range(3):
			var pts:=[Vector2(float(i)/12.,float(j)/3.),Vector2(float(i+1)/12.,float(j)/3.),Vector2(float(i+1)/12.,float(j+1)/3.),Vector2(float(i)/12.,float(j+1)/3.)]
			for k in [0,1,2,0,2,3]:
				var q:Vector2=pts[k]
				st.set_uv(q)
				st.set_normal(Vector3.FORWARD)
				st.add_vertex(Vector3(q.x*.24,(q.y-.5)*.14*(1.-q.x*.20),0))
	var node:=MeshInstance3D.new()
	node.mesh=st.commit()
	var m:=ShaderMaterial.new()
	m.shader=preload("res://flag.gdshader")
	m.set_shader_parameter("fabric_color",{"alpine":Color("#319f41"),"highland":Color("#6453cd"),"river":Color("#0facb4")}[sim.culture])
	m.set_shader_parameter("realm",["alpine","highland","river"].find(sim.culture))
	pivot.set_meta("cloth",m)
	node.material_override=m
	weather_mats.append(m)
	pivot.add_child(node)

func banner_angle()->float:
	# Keep the heraldry readable when wind points directly at the camera.
	var wind:float=-atan2(weather.wind_dir.y,weather.wind_dir.x)
	return wind+.42*sin(2.*(yaw-wind))+.24*sin(yaw-wind)

var frame_average:=.0167
var reduced_load:=false
func update_weather(dt:float):
	if dt>0. and dt<.25 and not menu_m7.is_open():
		frame_average=lerpf(frame_average,dt,minf(dt,1.))
		if frame_average>.033:reduced_load=true
		elif frame_average<.022:reduced_load=false
	weather.winter_mode(sim.get_meta("winter",false))
	weather.update(dt,focus)
	var quality:int=landscape.density
	# Keep the focus plane inside the shadow frustum even with a distant orthographic camera.
	weather.sun.directional_shadow_max_distance=camera.position.distance_to(focus)+maxf(12.,zoom*.85)
	if zoom>[48.,95.,120.][quality]:weather.sun.shadow_enabled=false
	var economize:bool=quality==0 or (reduced_load and quality==1)
	weather.sun.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL if economize else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	# Keep text and controls at native resolution while reducing fill cost.
	var scale_3d:=.76 if economize else 1.
	if not is_equal_approx(get_viewport().scaling_3d_scale,scale_3d):
		get_viewport().scaling_3d_scale=scale_3d
	var aa:=Viewport.MSAA_DISABLED if economize else Viewport.MSAA_2X
	if get_viewport().msaa_3d!=aa:get_viewport().msaa_3d=aa
	for id in mill_visuals:
		var sails=mill_visuals[id]
		sails.wind_factor=weather.strength
		sails.running=weather.effects
	for m in landscape.weather_mats:weather.apply_material(m)
	for m in weather_mats:weather.apply_material(m)
	for flag in flags_visual:
		flag.rotation.y=banner_angle()
		var cell:Vector2i=flag.get_meta("cell")
		var signal_id:int=2 if sim.flag_used(cell)>=sim.flag_capacity() else (0 if flag.get_meta("linked") else 1)
		if flag.get_meta("signal_id",-1)!=signal_id:
			flag.set_meta("signal_id",signal_id)
			flag.get_meta("cloth").set_shader_parameter("signal_id",signal_id)
	if weather_label!=null:
		weather_label.text="%02d:%02d · %s · Wind %d%%"%[int(weather.hour),int(fmod(weather.hour,1.)*60.),weather.LABELS[weather.mode],int(weather.strength*100.)]

func build_border_mesh(side:int=1):
	var tint:Color=Color("#de432f") if side==2 else {"alpine":Color("#51ad44"),"highland":Color("#7564ec"),"river":Color("#14bac5")}[sim.culture]
	preload("res://frontier.gd").draw(objects,sim.border_segments(side,side==2),landscape,tint,"TerritoryBorder" if side==1 else "EnemyBorder")

func building_model(b:Dictionary):
	var p:=Vector3.ZERO
	var footprint_cells:Array=sim.building_cells(b)
	for q in footprint_cells:p+=position_of(q)
	p/=footprint_cells.size()
	var size3:=Vector3(b.size.x*.90,0.75,b.size.y*.88)
	# A small stone footing anchors each building into continuous relief.
	var max_h:=landscape.sample(p.x,p.z)
	var min_h:=max_h
	for x in [-.5,.5]:
		for z in [-.5,.5]:
			var delta:=Vector3(x*size3.x,0,z*size3.z).rotated(Vector3.UP,-b.rot*PI/3.)
			var height:=landscape.sample(p.x+delta.x,p.z+delta.z)
			max_h=maxf(max_h,height)
			min_h=minf(min_h,height)
	p.y=max_h+.015
	var footing=box(objects,Vector3(p.x,(p.y+min_h-.035)/2.,p.z),Vector3(size3.x,maxf(.06,p.y-min_h+.035),size3.z),Color("#4e4235"))
	footing.rotation.y=-b.rot*PI/3.
	footing.material_override=preload("res://plinth.tres")
	if b.has("fire"):preload("res://fire_effect.gd").attach(objects,p)
	if b.get("fortified",false):
		for side in [-1,1]:
			for i in range(7):
				var local:=Vector3(side*size3.x*.5,.16,(i-3)*size3.z*.13)
				box(objects,p+local.rotated(Vector3.UP,-b.rot*PI/3.),Vector3(.085,.35+.04*(i%2),.085),Color("#75452b"))
	if not b.done:
		var phase:int=b.get("phase",0)
		var site:=Node3D.new()
		site.name="Construction_%s_Phase_%d"%[b.id,phase]
		objects.add_child(site)
		m8_buildings.civil_site(self,site,b,sim,p,size3)
		if b.get("builder",0)>0:
			var builder=Worker.new()
			builder.name="Builder_%s"%b.id
			site.add_child(builder)
			builder.setup(sim.culture,base_colors[sim.culture])
			builder.set_profession("builder")
			builder.position=p+Vector3(.22,.04,.22)
			var hammer=box(builder.arms[1],Vector3(0,-.24,.05),Vector3(.05,.16,.05),Color("#70513c"))
			box(hammer,Vector3(0,-.08,0),Vector3(.14,.07,.07),Color("#7f898c"))
			builder.arms[1].rotation.x=-1.05
		return
	var model:Node3D=m8_buildings.instantiate(self,objects,b,sim,p,size3)
	if model==null:return
	m8_buildings.register_motion(model,b)
	if b.type=="mill":
		var rotor:=model.find_child("MillSails",true,false) as Node3D
		if rotor!=null:
			rotor.set_script(MillSails)
			rotor.basis=mill_angles.get(b.id,rotor.basis)
			rotor.wind_factor=weather.strength
			rotor.running=weather.effects
			mill_visuals[b.id]=rotor


var architecture_near:=true
func update_camera():
	if is_walk_mode():return
	var show_details:bool=zoom<38.
	if architecture_near!=show_details:
		architecture_near=show_details
		for model in get_tree().get_nodes_in_group("M12StaticModels"):
			if is_ancestor_of(model):m8_buildings.set_overview(model,not show_details)
	camera.position=focus+Vector3(sin(yaw)*cos(deg_to_rad(41)),sin(deg_to_rad(41)),cos(yaw)*cos(deg_to_rad(41)))*170
	camera.look_at(focus)
	camera.size=zoom
	if is_instance_valid(menu_m7) and menu_m7.is_open():
		camera.size=12.
		camera.position-=camera.global_basis.x*3.4

var last_pick_ray:Array=[]
var last_pick_cell:Vector2i
func pick(mouse:Vector2)->Vector2i:
	var origin:=camera.project_ray_origin(mouse)
	var direction:=camera.project_ray_normal(mouse)
	var signature:=[origin,direction,terrain_build_count,sim.terrain_epoch]
	if signature!=last_pick_ray:
		last_pick_ray=signature
		last_pick_cell=landscape.ray_pick(origin,direction)
	return last_pick_cell

# A click on a raised flag should select its base, not the tile behind it.
func road_pick(mouse:Vector2)->Vector2i:
	var cell:=pick(mouse)
	if selection not in ["inspect","road"]:return cell
	var distance:=clampf(140./zoom,4.,13.)
	for pivot in flags_visual:
		if not is_instance_valid(pivot) or camera.is_position_behind(pivot.global_position):continue
		var point:Vector2i=pivot.get_meta("cell")
		if not sim.flags.has(point):continue
		var origin:=camera.unproject_position(pivot.global_position)
		var end:=camera.unproject_position(pivot.to_global(Vector3(.56,0,0)))
		var base:=camera.unproject_position(pivot.global_position-Vector3.UP*.71)
		var d:=minf(mouse.distance_to(Geometry2D.get_closest_point_to_segment(mouse,origin,end)),mouse.distance_to(Geometry2D.get_closest_point_to_segment(mouse,origin,base)))
		if d<distance:
			distance=d
			cell=point
	return cell

func hex_marker(parent:Node3D,p:Vector2i,color:Color,scale_value:float=.93):
	if not sim.tiles.has(p):return
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var center:=Hex.world(p)
	for i in range(6):
		var a:=center.lerp(Hex.corner_world(p,i),scale_value)
		var b:=center.lerp(Hex.corner_world(p,i+1),scale_value)
		for q in [a,b,center]:
			st.add_vertex(Vector3(q.x,landscape.sample(q.x,q.y)+.08,q.y))
	var mesh:=MeshInstance3D.new()
	mesh.mesh=st.commit()
	var material:=StandardMaterial3D.new()
	material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode=BaseMaterial3D.CULL_DISABLED
	material.albedo_color=color
	mesh.material_override=material
	mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mesh)

func hover(p:Vector2i):
	if p==last_hover and marker.get_meta("tool","")==selection:return
	marker.set_meta("tool",selection)
	last_hover=p
	clear(marker)
	if sim.catalogue.has(selection) and selection!="hq":
		var fp:Dictionary=sim.footprint(selection,p,rotation_index)
		var reason:String=sim.placement(selection,p,rotation_index)
		preview_building(p,fp,reason=="")
		var c:=Color("#55ba62") if reason=="" else Color("#d85546")
		for q in fp.cells:
			hex_marker(marker,q,c)
		hex_marker(marker,fp.flag,Color("#efc751"),.72)
		status.text=sim.catalogue[selection].name+" · "+("Bau möglich" if reason=="" else reason)
	elif selection=="flag":
		var reason:String=sim.flag_reason(p)
		hex_marker(marker,p,Color("#55ba62") if reason=="" else Color("#d85546"),.75)
		status.text="Flagge möglich" if reason=="" else reason
	

var removal_key:=""
var removal_time:=0
var action_notice:=""
var notice_end:=0
func site_action(key:int):
	var b:Dictionary=sim.buildings.get(inspect_building,{})
	if b.has("fire"):return
	if key==KEY_G and not b.is_empty() and inspect_building>1:
		if sim.military.garrisons.has(b.type):
			action_notice=sim.fortify(b)
		elif not sim.catalogue[b.type].output.is_empty():
			var goals:Array=sim.industry.storage_goals
			b.goal=int(goals[(goals.find(float(b.get("goal",0)))+1)%goals.size()])
			action_notice="Lagerziel · "+(str(b.goal) if b.goal else "unbegrenzt")
		else:return
	elif key==KEY_X and (inspect_building>1 or inspect_road>=0 or sim.flags.has(inspect_flag)):
		var token:=str([inspect_building,inspect_road,inspect_flag])
		if token!=removal_key or Time.get_ticks_msec()>removal_time:
			removal_key=token
			removal_time=Time.get_ticks_msec()+int(sim.construction.confirm_ms)
			action_notice="Nochmals X zum Abreißen"
			if inspect_building>1:
				action_notice+=" · Rückgewinnung: "+hud_m8.formatted_goods(sim.salvage(b))
		else:
			removal_key=""
			if inspect_building>1:action_notice=sim.dismantle(inspect_building)
			elif inspect_road>=0:action_notice=sim.remove_link(inspect_road)
			elif sim.graph.adjacency.get(inspect_flag,[]).is_empty() and sim.flags[inspect_flag].is_empty() and not sim.buildings.values().any(func(site):return site.flag==inspect_flag):
				sim.flags.erase(inspect_flag)
				sim.reserved.erase(inspect_flag)
				sim.revision+=1
				sim.decor_epoch+=1
				action_notice="Fahne entfernt"
			else:action_notice="Fahne noch in Benutzung"
			if "entfernt" in action_notice:cancel_tool()
	else:return
	notice_end=Time.get_ticks_msec()+3400
	status.text=action_notice
	hud_m8.next_update=0.

func marker_at(mouse:Vector2)->Vector2i:
	var hit:=Vector2i(-1,-1)
	if not build_overlay.visible or not build_overlay.show_sites:return hit
	var radius:=clampf(12.*15./zoom,9.,22.)
	for cell in build_overlay.visible_markers:
		var distance:=camera.unproject_position(position_of(cell)+Vector3.UP*.29).distance_to(mouse)
		if distance<radius:
			hit=cell
			radius=distance
	return hit

func activate_marker(cell:Vector2i)->bool:
	if not build_overlay.show_sites or not build_overlay.visible or not build_overlay.visible_markers.has(cell):return false
	var kind:String=build_overlay.visible_markers[cell]["class"]
	if kind=="flag":
		hud_m8.close_popups()
		cancel_tool()
		if sim.add_flag(cell):
			inspect_flag=cell
			status.text="Fahne gesetzt"
		else:status.text="Fahne hier nicht möglich"
	else:
		var key:String=build_overlay.visible_markers[cell].type
		if sim.placement(key,cell,rotation_index)!="":return false
		cancel_tool()
		hud_m8.open_gallery(hud_m8.size_tab(kind),cell)
	return true

func attack_target(p:Vector2i)->Dictionary:
	if not sim.tiles.has(p) or not sim.tiles[p].seen:return {}
	if rival_controller.active:
		var enemy=rival_controller.ai
		for host in [enemy,sim]:
			if not host.occupied.has(p):continue
			var post:Dictionary=host.buildings[host.occupied[p]]
			if not host.military.garrisons.has(post.type) or not post.done or post.has("fire"):continue
			var reclaim:bool=host==sim
			if reclaim and (not post.get("captured",false) or not enemy.enemy_posts.has(post.p)):continue
			if not reclaim and (not post.occupied or post.get("captured",false)):continue
			var guards:Array=enemy.enemy_posts[post.p].garrison if reclaim else post.garrison
			return {"id":post.id,"title":host.catalogue[post.type].name,"guards":guards.size(),"reclaim":reclaim}
	elif sim.enemy_posts.has(p) and sim.enemy_posts[p].owner==2 and not sim.enemy_posts[p].burned:
		return {"id":-1,"title":"Wachposten","guards":sim.enemy_posts[p].garrison.size(),"reclaim":false}
	return {}

func click(p:Vector2i,auto_split:bool=false):
	stop_pan()
	chapter_time=0.
	removal_key=""
	notice_end=0
	if not sim.tiles.has(p):return
	if selection=="inspect" and activate_marker(p):return
	if is_instance_valid(hud_m8):hud_m8.close_popups()
	if selection=="inspect":info.text=""
	var first_id:int=sim.next_carrier_id
	inspect_flag=Vector2i(-999,-999)
	inspect_road=-1
	rescue_target=-1
	inspect_building=-1
	held_cell=Vector2i(-1,-1)
	attack_cell=Vector2i(-1,-1)
	if selection=="attack":selection="inspect"
	if selection=="inspect" and not attack_target(p).is_empty():
		attack_cell=p
		info.text="Angriffsziel"
		hud_m8.next_update=0.
		return
	if selection=="inspect" and not sim.occupied.has(p) and hud_m8.deposit(p)!="":
		info.text=hud_m8.deposit(p)
		return
	if selection=="flag":
		var midroad:bool=sim.road_cells.has(p)
		status.text=("Weg geteilt; Waren bleiben unterwegs" if midroad else "Flagge gesetzt") if sim.add_flag(p) else "Flagge hier nicht möglich"
	elif selection=="road":
		if road_path.is_empty():
			if sim.flags.has(p):road_path.append(p);status.text="Zielflagge oder freie Wegpunkte wählen"
			else:status.text="Startflagge anklicken"
		elif p!=road_path.front():
			var tail:=road_preview_to(p)
			if tail.is_empty():status.text="Kein legaler Weg zu diesem Feld"
			else:
				for q in tail.slice(1):road_path.append(q)
				if sim.flags.has(p):
					if sim.connect_road(road_path):
						var count:=0
						if auto_split or auto_split_roads:
							for i in range(4,road_path.size()-1,4):
								if sim.add_flag(road_path[i]):count+=1
						selection="inspect"
						status.text="Weg verbunden · %d zusätzliche Flaggen"%count if auto_split or auto_split_roads else "Weg verbunden"
					else:status.text="Ungültiger Weg; neu beginnen"
					road_path.clear()
				else:status.text="Wegpunkt hinzugefügt"
	elif sim.catalogue.has(selection):
		var id:int=sim.place(selection,p,rotation_index)
		if id>0:
			cancel_tool()
			inspect_building=id
			sim.buildings[id].walk_to_site=true
			status.text="Baustelle direkt angeschlossen" if not sim.route(sim.hq_flag,sim.buildings[id].flag).is_empty() else "Baustelle gesetzt · Mit Weg die goldene Fahne ans Haupthaus anschließen"
		else:status.text=sim.placement(selection,p,rotation_index)
	elif rival_controller.active and rival_controller.ai.occupied.has(p) and sim.tiles[p].seen:
		var b:Dictionary=rival_controller.ai.buildings[rival_controller.ai.occupied[p]]
		if b.has("fire"):
			rescue_target=b.id
			info.text="Brand"
			return
		if b.get("captured",false) and sim.enemy_posts.has(b.p):
			held_cell=b.p
			info.text="Eigener eroberter Posten · Besatzung "+str(sim.enemy_posts[b.p].garrison.size())
			return
		info.text="Feind: "+rival_controller.ai.catalogue[b.type].name+" · "+("Fertig" if b.done else rival_controller.ai.phase_name(b))+" · Besatzung "+str(b.get("garrison",[]).size())
	elif sim.enemy_posts.has(p) and sim.tiles[p].seen:
		var e:Dictionary=sim.enemy_posts[p]
		if e.owner==1:held_cell=p
		info.text=("Eigener eroberter Posten" if e.owner==1 else "Feindlicher Posten")+" · Besatzung "+str(e.garrison.size())
	elif sim.occupied.has(p):
		inspect_building=int(sim.occupied[p])
		var b:Dictionary=sim.buildings[sim.occupied[p]]
		info.text=describe(b.type)+"\n"+sim.phase_name(b)+" · Vorrat "+str(b.stock)+"\nAusstehende Bestellung: "+str(b.get("waiting",{}))+"\nUnterwegs: "+str(b.requested)
		if sim.military.garrisons.has(b.type):info.text+="\nBesatzung "+str(b.get("garrison",[]).size())+"/"+str(sim.military.garrisons[b.type].capacity)+" · Rang "+str(b.get("garrison",[]).map(func(u):return u.rank))
	elif sim.flags.has(p):
		inspect_flag=p
		inspect_logistics()
		if selection=="inspect" and sim.buildings.values().any(func(site):return site.flag==p):
			selection="road"
			road_path.assign([p])
			status.text="Ziel-Fahne wählen · Rechtsklick bricht ab"
	elif sim.road_cells.has(p):
		inspect_road=int(sim.road_cells[p])
		inspect_logistics()
	if sim.next_carrier_id>first_id:
		sim.dispatch_new(first_id)
		if selection=="road":info.text="Neue Träger starten am Haupthaus. Goldene Fahnen brauchen noch einen Anschluss. Rote Fahnen sind voll."
	last_hover=Vector2i(-200,-200)
	
func zoom_at(mouse:Vector2,factor:float):
	if not is_finite(factor) or factor<=0:return
	target_zoom=clampf(target_zoom*factor,4,180)
	zoom_anchor=mouse
	zoom_anchor_active=true

func zoom_ground_hit(mouse:Vector2)->Vector3:
	var origin:=camera.project_ray_origin(mouse)
	var dir:=camera.project_ray_normal(mouse)
	if absf(dir.y)>.001:return origin-dir*origin.y/dir.y
	return focus

func advance_zoom(dt:float):
	var old_hit:=zoom_ground_hit(zoom_anchor) if zoom_anchor_active else Vector3.ZERO
	if chapter_time>0. and not zoom_anchor_active:
		chapter_time=maxf(0.,chapter_time-dt)
		zoom=target_zoom+6.*smoothstep(0.,2.8,chapter_time)
	else:
		chapter_time=0.
		zoom=lerpf(zoom,target_zoom,1.-exp(-dt*10.))
	if absf(zoom-target_zoom)<.0001:zoom=target_zoom
	update_camera()
	if zoom_anchor_active:
		var delta:=old_hit-zoom_ground_hit(zoom_anchor)
		focus+=Vector3(delta.x,0,delta.z)
		var axial:=Hex.fractional(Vector2(focus.x,focus.z))
		axial.x=clampf(axial.x,0,sim.size-1)
		axial.y=clampf(axial.y,0,sim.size-1)
		focus.x=axial.x+axial.y*.5
		focus.z=axial.y*Hex.SQRT3*.5
		update_camera()
		if zoom==target_zoom:zoom_anchor_active=false

func accept_scroll(kind:String,direction:int,position:Vector2)->bool:
	var now:=Time.get_ticks_msec()
	# macOS normally emits precise scrolling as PanGesture, not MouseButton.
	# Suppress a second representation of the same scroll if a backend emits both.
	if kind!=last_scroll_type and direction==last_scroll_dir and now-last_scroll_ms<=30 and position.distance_to(last_scroll_pos)<12.0:return false
	last_scroll_type=kind
	last_scroll_dir=direction
	last_scroll_pos=position
	last_scroll_ms=now
	return true

func typing_focus()->bool:
	var control:=get_viewport().gui_get_focus_owner()
	return control is LineEdit or control is TextEdit or control is SpinBox

func _unhandled_input(event:InputEvent):
	if event is InputEventMouseButton or event is InputEventPanGesture or event is InputEventMagnifyGesture:stop_pan()
	if is_instance_valid(menu_m7):
		if is_instance_valid(hud_m8) and not menu_m7.is_open() and event is InputEventKey and event.pressed and not event.echo and not typing_focus():
			if event.keycode==KEY_ESCAPE and hud_m8.close_popups():return
			if event.keycode in [KEY_G,KEY_X] and selection=="inspect" and not is_instance_valid(hud_m8.gallery):
				site_action(event.keycode)
				return
			if event.keycode==KEY_B:
				hud_m8.open_gallery()
				return
		if is_instance_valid(hud_m8) and is_instance_valid(hud_m8.gallery):
			if not menu_m7.is_open() and event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
				activate_marker(marker_at(event.position))
			if (event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE) or (event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_RIGHT):hud_m8.close_gallery()
			return
		if event is InputEventKey and event.pressed and not event.echo and not typing_focus() and (event.keycode==KEY_M or (event.keycode==KEY_ESCAPE and menu_m7.is_open())):
			menu_m7.toggle_menu();get_viewport().set_input_as_handled();return
		if menu_m7.is_open():return
	if event is InputEventKey and event.pressed and not event.echo and not typing_focus() and not event.ctrl_pressed and not event.meta_pressed and not event.alt_pressed and event.keycode==KEY_F:
		toggle_walk_mode();get_viewport().set_input_as_handled();return
	if is_walk_mode():
		if player_avatar.handle_input(event):get_viewport().set_input_as_handled()
		return
	if event is InputEventMagnifyGesture:
		if event.factor>0 and is_finite(event.factor):
			zoom_at(event.position,1.0/event.factor)
			get_viewport().set_input_as_handled()
		return
	if event is InputEventPanGesture:
		if absf(event.delta.y)>.0001 and absf(event.delta.y)>=absf(event.delta.x):
			var direction:=1 if event.delta.y>0 else -1
			if accept_scroll("pan",direction,event.position):zoom_at(event.position,exp(clampf(event.delta.y*.12,-.45,.45)))
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE):
		zoom_anchor_active=false
		var right:=Vector3(cos(yaw),0,-sin(yaw))
		var forward:=Vector3(sin(yaw),0,cos(yaw))
		focus+=(-right*event.relative.x-forward*event.relative.y)*zoom/maxf(1,get_viewport().get_visible_rect().size.y)
	if event is InputEventMouseButton and event.pressed:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			var direction:=1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1
			if accept_scroll("wheel",direction,event.position):zoom_at(event.position,.86 if direction<0 else 1.16)
			get_viewport().set_input_as_handled()
		elif event.button_index==MOUSE_BUTTON_RIGHT:
			if not hud_m8.close_popups():cancel_tool()
		elif event.button_index==MOUSE_BUTTON_LEFT:
			if selection=="inspect" and activate_marker(marker_at(event.position)):return
			click(road_pick(event.position),event.shift_pressed)
	if event is InputEventKey and event.pressed and not event.echo:
		if typing_focus():return
		if event.ctrl_pressed or event.meta_pressed or event.alt_pressed:return
		if event.keycode in [KEY_F5,KEY_F6,KEY_F7,KEY_F8]:
			bookmark(event.keycode-KEY_F5+1,event.shift_pressed)
			get_viewport().set_input_as_handled()
			return
		if event.keycode in [KEY_PLUS,KEY_KP_ADD] or event.unicode==43:
			zoom_at(get_viewport().get_visible_rect().get_center(),.86)
			get_viewport().set_input_as_handled()
		elif event.keycode in [KEY_MINUS,KEY_KP_SUBTRACT] or event.unicode==45:
			zoom_at(get_viewport().get_visible_rect().get_center(),1.16)
			get_viewport().set_input_as_handled()
		elif event.keycode==KEY_F3 and is_instance_valid(performance_label):
			performance_label.visible=not performance_label.visible
		elif event.keycode==KEY_P and sim.buildings.has(inspect_building):
			var b:Dictionary=sim.buildings[inspect_building]
			if b.done and sim.catalogue[b.type].cycle>0:
				b.paused=not b.get("paused",false);status.text="Produktion pausiert" if b.paused else "Produktion läuft"
		elif event.keycode==KEY_T:rotation_index=(rotation_index+1)%6;last_hover=Vector2i(-200,-200)
		elif event.keycode==KEY_ESCAPE:cancel_tool()
		elif event.keycode==KEY_R:
			focus=Vector3(Hex.world(sim.start).x,0,Hex.world(sim.start).y);zoom=34;target_zoom=34;yaw=deg_to_rad(38);zoom_anchor_active=false

func _process(dt:float):
	if sim.tiles.is_empty():return
	var menu_open:bool=is_instance_valid(menu_m7) and menu_m7.is_open()
	if is_instance_valid(base_ui_layer):base_ui_layer.visible=not menu_open
	var movement:=Vector2.ZERO
	if menu_open:
		zoom_anchor_active=false
		if is_instance_valid(build_overlay):
			build_overlay.hide()
			if is_instance_valid(build_overlay.tooltip):build_overlay.tooltip.hide()
		if is_instance_valid(hud_m8):hud_m8.close_popups()
		return
	if is_network_game() and is_walk_mode():player_avatar.exit()
	if is_walk_mode():
		player_avatar.process_controls(dt)
	else:
		if not menu_open and not typing_focus() and Input.is_key_pressed(KEY_W):movement.y-=1
		if not menu_open and not typing_focus() and Input.is_key_pressed(KEY_S):movement.y+=1
		if not menu_open and not typing_focus() and Input.is_key_pressed(KEY_A):movement.x-=1
		if not menu_open and not typing_focus() and Input.is_key_pressed(KEY_D):movement.x+=1
		focus+= (Vector3(cos(yaw),0,-sin(yaw))*movement.x+Vector3(sin(yaw),0,cos(yaw))*movement.y)*dt*zoom*0.7
		var axial:=Hex.fractional(Vector2(focus.x,focus.z))
		axial.x=clampf(axial.x,0,sim.size-1)
		axial.y=clampf(axial.y,0,sim.size-1)
		focus.x=axial.x+axial.y*.5
		focus.z=axial.y*Hex.SQRT3*.5
		if not menu_open and not typing_focus() and Input.is_key_pressed(KEY_Q):yaw-=dt;zoom_anchor_active=false
		if not menu_open and not typing_focus() and Input.is_key_pressed(KEY_E):yaw+=dt;zoom_anchor_active=false
		if movement!=Vector2.ZERO:
			stop_pan()
			zoom_anchor_active=false
		advance_zoom(dt)
	update_weather(dt)
	if not landscape.base_weather_mats.is_empty():
		var ground:ShaderMaterial=landscape.base_weather_mats[0]
		ground.set_shader_parameter("build_grid",not menu_open and selection!="road" and not is_instance_valid(hud_m8.gallery) and (selection=="flag" or sim.catalogue.has(selection) or (is_instance_valid(build_overlay) and build_overlay.show_sites)))
		ground.set_shader_parameter("realm",["alpine","highland","river"].find(sim.culture))
	m8_buildings.update_motions(dt,weather.effects and current_speed>0.,current_speed)
	accumulator=minf(accumulator+minf(dt,0.25)*current_speed,0.5)
	while accumulator>=0.1:
		sim.tick(0.1)
		if rival_controller.active:rival_controller.tick(.1)
		accumulator-=0.1
	var desired_level:=0 if zoom<22. else (1 if zoom<43. else 2)
	if desired_level!=model_level:
		model_level=desired_level
		previous_revision=-1
		if is_instance_valid(rival_visual):rival_visual.last_revision=-1
	if sim.revision!=previous_revision:
		rebuild(false)
	if is_instance_valid(rival_visual):
		if rival_visual.last_revision!=rival_controller.ai.revision or rival_visual.last_player_terrain_epoch!=sim.terrain_epoch:rival_visual.rebuild()
		rival_visual.animate(dt,accumulator)
	if sim.logistics_revision!=previous_logistics_revision:refresh_goods()
	if is_instance_valid(job_visual):job_visual.animate(dt,accumulator)
	if is_instance_valid(ai_job_visual):ai_job_visual.animate(dt,accumulator)
	for i in range(sim.roads.size()):animate_carrier(i,dt,accumulator)
	for b in sim.buildings.values():
		if not b.done and b.get("builder",0)>0:
			var site=objects.get_node_or_null("Construction_%s_Phase_%d"%[b.id,b.get("phase",0)])
			if site!=null:
				var builder=site.get_node_or_null("Builder_%s"%b.id)
				if builder!=null:
					if b.has("crew_path"):
						var path:Array=b.crew_path
						var walked:float=minf(b.crew_step+accumulator*float(sim.rules.dirt_speed),path.size()-1)
						var step:=mini(floori(walked),path.size()-2)
						var start_pos:=position_of(path[step])
						var end_pos:=position_of(path[step+1])
						var at:=start_pos.lerp(end_pos,walked-step)
						at.y=landscape.sample(at.x,at.z)+.053
						builder.animate(at,end_pos-start_pos,dt,current_speed,false)
						continue
					builder.working=b.get("phase_paid",false)
					builder.apply_costume(false,false)
					var hammer_time:=fmod((float(b.progress)+accumulator)*1.47,1.)
					var lift:float=smoothstep(.04,.64,hammer_time)-smoothstep(.64,.79,hammer_time) if b.get("phase_paid",false) else 0.
					builder.arms[1].rotation.x=-.36-lift*1.52
					builder.forearms[1].rotation.x=-.24-lift*.45
					builder.torso.rotation.x=.33-.28*lift
					builder.torso.rotation.y=.18*lift
					builder.arms[0].rotation.x=-.48+.21*lift
	animate_military(dt)
	inspect_logistics()
	if stock_label.is_visible_in_tree():
		stock_label.text="Holz %d · Bretter %d · Stein %d · Lehm %d\nKorn %d · Fisch %d · Eisen %d · Kohle %d\nBarren %d · Werkzeuge %d · Soldaten %d"%[sim.stock.get("wood",0),sim.stock.get("boards",0),sim.stock.get("stone",0),sim.stock.get("clay",0),sim.stock.get("grain",0),sim.stock.get("fish",0),sim.stock.get("iron",0),sim.stock.get("coal",0),sim.stock.get("bars",0),sim.stock.get("tools",0),sim.stock.get("soldier",0)]
		var queued:=0
		var waiting:=0
		for p in sim.flags:queued+=sim.flags[p].size()
		for r in sim.roads:
			if r.state.begins_with("waiting"):waiting+=1
		stock_label.text+="\nFlaggenwaren %d · Rückstau %d · freie Lasttiere %d"%[queued,waiting,sim.animals_available]
		if rival_controller.active:stock_label.text+="\n"+("LAN · Gegenreich" if rival_controller.guest_controlled else "KI aktiv · "+str(rival_controller.difficulty))+" · Erkunden für Feinddaten"
		if preload("res://endless.gd").is_enabled(sim):stock_label.text+="\nEndlosspiel · Stufe %d"%int(preload("res://realms.gd").state(sim).get("endless_tier",0))
		stock_label.text+="\nAngriffe %d · Eroberungen %d"%( [sim.battles.size(),sim.battle_history.filter(func(b):return b.result=="capture").size()] )
		stock_label.text+="\nBauarbeiter %d/%d · Hämmer frei %d"%[sim.crew.size(),sim.builder_capacity(),sim.stock.get("hammer",0)]
	if not menu_open and not (is_instance_valid(hud_m8) and is_instance_valid(hud_m8.gallery)):
		hover(road_pick(get_viewport().get_mouse_position()) if selection=="road" else pick(get_viewport().get_mouse_position()))
	if is_instance_valid(build_overlay):
		build_overlay.visible=not menu_open
		if not menu_open:
			build_overlay.update()
			if is_instance_valid(hud_m8.gallery):build_overlay.tooltip.hide()
		elif is_instance_valid(build_overlay.tooltip):build_overlay.tooltip.hide()
	if is_instance_valid(menu_m7):menu_m7.update(dt)
	if is_instance_valid(hud_m8):hud_m8.update(dt)
	if is_instance_valid(audio_controller):audio_controller.tick(dt)
	update_performance_meter(dt)

func make_soldier(parent:Node3D,p:Vector3,enemy:bool)->Node3D:
	var figure=Worker.new()
	figure.custom_rig=true
	parent.add_child(figure)
	figure.setup("highland" if enemy else sim.culture,Color("#a43b35") if enemy else Color("#4b6685"))
	figure.set_profession("soldier")
	figure.position=p
	if Worker.legacy_for_tests:
		box(figure.torso,Vector3(-.15,.12,.13),Vector3(.20,.25,.07),Color("#8b7957"))
		box(figure.torso,Vector3(-.15,.12,.17),Vector3(.028,.22,.012),Color("#edc176"))
		box(figure.torso,Vector3(-.15,.15,.17),Vector3(.18,.028,.012),Color("#edc176"))
	box(figure.arms[1],Vector3(0,-.15,.05),Vector3(.17,.032,.05),Color("#bd813b"))
	box(figure.arms[1],Vector3(0,-.28,.05),Vector3(.045,.38,.035),Color("#a8b2b6"))
	return figure

func enemy_model(e:Dictionary):
	var p:=position_of(e.p)
	var color:=Color("#a33f35") if e.owner==2 else Color("#657d9c")
	box(objects,p+Vector3(0,.35,0),Vector3(.72,.7,.72),Color("#a39179"))
	cone(objects,p+Vector3(0,.95,0),.55,.55,color)
	box(objects,p+Vector3(0,1.3,0),Vector3(.06,.55,.06),Color("#514337"))
	box(objects,p+Vector3(.15,1.48,0),Vector3(.28,.22,.025),color)
	var figures:Array=[]
	for i in range(e.garrison.size()):
		figures.append(make_soldier(objects,p+Vector3(.5+i*.2,.04,.3),e.owner==2))
	enemy_visuals[e.p]=figures

func animate_military(dt:float):
	for battle in sim.battles:
		if not military_visuals.has(battle.id):continue
		var actors:Array=military_visuals[battle.id]
		var index:=mini(int(battle.distance),battle.path.size()-2)
		var a:=position_of(battle.path[index])
		var b:=position_of(battle.path[index+1])
		var f:=clampf(float(battle.distance)-index,0.,1.)
		var guards:Array=enemy_visuals.get(battle.target,[])
		var pairs=mini(guards.size(),actors.size())
		var engaged:bool=battle.state=="duel"
		var arrival=smoothstep(0.,1.,1.-(battle.path.size()-1.-battle.distance)/3.)
		var center=position_of(battle.target)+Vector3(0,0,.8)
		for defending in [false,true]:
			var team=guards if defending else actors
			for i in team.size():
				var figure=team[i]
				var slot:Vector3=center+preload("res://ai_visual.gd").formation(i,pairs,defending,battle.duel)
				var stand:Vector3=center+Vector3(.5+i*.2,0,-.5) if defending else a.lerp(b,f)+Vector3((i-.5)*.24,0,.24)
				var target:=stand.lerp(slot,arrival)
				target.y=landscape.sample(target.x,target.z)+.035
				var facing=Vector3.LEFT if defending else Vector3.RIGHT
				figure.working=engaged and i<pairs
				figure.animate(target,facing if engaged else (slot-stand).normalized(),dt,0. if engaged or (defending and arrival==0.) else 1.3*current_speed,false)
				if engaged and i<pairs:preload("res://battle_pose.gd").apply(figure,battle.duel+.055*(i%3),defending)

func road_preview_to(target:Vector2i)->Array:
	var key:="%s:%s:%s:%s"%[sim.get_instance_id(),sim.revision,hash(road_path),target]
	if key==road_preview_key:return road_preview_cache
	road_preview_key=key
	road_preview_cache=compute_road_preview(target)
	return road_preview_cache

func compute_road_preview(target:Vector2i)->Array:
	return route_between(sim,road_path,target)

func route_between(sim,road_path:Array,target:Vector2i)->Array:
	if road_path.is_empty() or road_path.has(target) or not sim.tiles.has(target):return []
	var from:Vector2i=road_path.back()
	var queue:Array=[from]
	var previous:Dictionary={from:from}
	var cursor:=0
	while cursor<queue.size():
		var p:Vector2i=queue[cursor];cursor+=1
		if p==target:break
		for d in Hex.DIRS:
			var q:Vector2i=p+d
			if previous.has(q) or road_path.has(q) or not sim.tiles.has(q) or not sim.owned(q) or not sim.tiles[q].seen:continue
			var t:Dictionary=sim.tiles[q]
			if t.water or t.trees>0 or t.ore!="" or sim.occupied.has(q) or sim.road_cells.has(q) or sim.foreign_occupied(q) or sim.job_claims.has(q):continue
			if sim.rival()!=null and sim.rival().job_claims.has(q):continue
			if sim.flags.has(q) and q!=target:continue
			if absf(float(t.height)-float(sim.tiles[p].height))>float(sim.build_rules.road.max_slope):continue
			previous[q]=p;queue.append(q)
	if not previous.has(target):return []
	var path:Array=[target]
	while path.front()!=from:path.push_front(previous[path.front()])
	return path

func setup_performance_meter():
	var layer:=CanvasLayer.new();layer.layer=40;add_child(layer)
	performance_label=Label.new();performance_label.position=Vector2(308,100)
	performance_label.add_theme_color_override("font_color",Color("#f3f0d0"))
	performance_label.add_theme_color_override("font_shadow_color",Color.BLACK)
	performance_label.add_theme_constant_override("shadow_offset_x",2)
	performance_label.add_theme_constant_override("shadow_offset_y",2)
	performance_label.add_theme_font_size_override("font_size",14)
	layer.add_child(performance_label);performance_label.hide()

func update_performance_meter(dt:float):
	if not is_instance_valid(performance_label) or not performance_label.visible:return
	performance_clock+=dt
	if performance_clock<.5:return
	performance_clock=0.
	if DisplayServer.get_name()=="headless":
		performance_label.text="Headless: keine GPU-/FPS-Messung"
		return
	performance_label.text="FPS %d · Prozess %.1f ms · Drawcalls %d
Gebäude %d · Träger %d · Terrain-Neubauten %d · Dekor-Updates %d"%[
		Engine.get_frames_per_second(),Performance.get_monitor(Performance.TIME_PROCESS)*1000.,
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		sim.buildings.size(),sim.roads.size(),terrain_build_count,decor_refresh_count]

func _exit_tree():
	if is_instance_valid(audio_controller):audio_controller.shutdown()

func preview_building(p:Vector2i,fp:Dictionary,valid:bool):
	if not sim.tiles.has(p) or not sim.catalogue[selection].enabled:return
	var center:=Vector3.ZERO
	var top:float=-INF
	for cell in fp.cells:
		if not sim.tiles.has(cell):return
		var point:=position_of(cell)
		center+=point
		top=maxf(top,point.y)
	center/=fp.cells.size()
	center.y=top+.045
	var plan:Dictionary={"id":-1,"type":selection,"rot":rotation_index}
	var model=m8_buildings.instantiate(self,marker,plan,sim,center,Vector3(fp.size.x*.90,.75,fp.size.y*.88))
	if model==null:return
	var tint:=StandardMaterial3D.new()
	tint.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	tint.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	tint.albedo_color=Color(.18,.95,.6,.23) if valid else Color(1.,.12,.08,.56)
	for part in model.find_children("*","MeshInstance3D",true,false):
		part.material_overlay=tint
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func cancel_tool():
	rescue_target=-1
	inspect_building=-1
	inspect_road=-1
	inspect_flag=Vector2i(-999,-999)
	info.text=""
	selection="inspect"
	held_cell=Vector2i(-1,-1)
	attack_cell=Vector2i(-1,-1)
	attack_source=-1
	road_path.clear()
	catalogue_box.select(0)
	clear(marker)
	last_hover=Vector2i(-200,-200)
	status.text="Gebäude, Flagge oder Weg auswählen"

func suggest_connection():
	if selection!="inspect" or not sim.buildings.has(inspect_building):return
	var target:Vector2i=sim.buildings[inspect_building].flag
	if target==sim.hq_flag or not sim.route(sim.hq_flag,target).is_empty():return
	var best:Array=[]
	road_path.clear()
	for flag in sim.flags:
		if flag==target:continue
		if flag!=sim.hq_flag and sim.route(sim.hq_flag,flag).is_empty():continue
		road_path.assign([flag])
		var path:=compute_road_preview(target)
		if not path.is_empty() and (best.is_empty() or path.size()<best.size()):best=path
	road_path.clear()
	if best.is_empty():
		status.text="Kein freier Anschluss · Setze eine Zwischenflagge"
		return
	selection="road"
	road_path.assign(best.slice(0,best.size()-1))
	last_hover=Vector2i(-200,-200)
	status.text="Goldene Zielfahne anklicken · Rechtsklick verwirft den Weg"

func open_trial():
	menu_m7.close_menu()
	load_saved_world("res://probe_m20.save")
	current_speed=1.
	hud_m8.select_hq()
	hud_m8.update(.3)
	print("M52_PROBE ",sim.culture," ",sim.buildings.size()," ",sim.roads.size())


var chapter_time:=0.
func begin_chapter():
	chapter_time=2.8
	zoom=target_zoom+6.
	update_camera()

var chapter_pan:Tween
func stop_pan():
	if chapter_pan and chapter_pan.is_valid():chapter_pan.kill()

func finish_chapter(kind:String):
	stop_pan()
	var site:Dictionary={}
	for candidate in sim.buildings.values():
		if candidate.type==kind and candidate.done and not sim.route(candidate.flag,sim.hq_flag).is_empty():
			site=candidate
			break
	if site.is_empty():return
	var previous:=focus
	var destination:=position_of(site.p)
	destination.y=0.
	var hq:=position_of(sim.start)
	hq.y=0.
	chapter_pan=create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	chapter_pan.tween_property(self,"focus",destination,1.25)
	chapter_pan.tween_interval(.45)
	chapter_pan.tween_property(self,"focus",hq,1.55)
	chapter_pan.tween_property(self,"focus",previous,1.1)

func open_coast():
	if menu_m7.front.network.peer:menu_m7.front.network.stop()
	menu_m7.close_menu()
	load_saved_world("res://coast.save")
	current_speed=1.
	hud_m8.select_hq()
	print("COAST_READY ",sim.buildings.size()," ",preload("res://realms.gd").state(sim).ships)
