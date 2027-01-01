extends CanvasLayer
const Pack=preload("res://werkstatt.gd")
## Settlement menu, campaign and logistics.
const Hex=preload("res://hex_grid.gd")
const Ui=preload("res://ui_theme_m8.gd")
signal audio_changed(enabled:bool,volume:float)
const CULTURES=["alpine","highland","river"]
const CULTURE_NAMES=["Alpenbund","Hochlandclans","Flussreich"]
const SIZES=[64,128,256]
const LEVELS=["easy","normal","hard"]
const ACCENT=Color("#d9b66f")
const PALE=Color("#f0e5c7")
const MUTED=Color("#b9c9b9")
var game:Node3D
var menu_root:Control
var hud_root:Control
var menu_panel:PanelContainer
var minimap:Control
const Info=preload("res://info_window.gd")
var goal_button:Button
var goal_name:Label
var goal_status:Label
var goal_progress:ProgressBar
var goal_site:Label
var mission_panel:PanelContainer
var mission_label:Label
var mode_label:Label
var description_label:Label
var action_label:Label
var culture_choice:OptionButton
var culture_summary:Label
var portrait:Control
var size_choice:OptionButton
var difficulty_choice:OptionButton
var season:OptionButton
var seed_choice:SpinBox
var nature_setting:OptionButton
var weather_setting:OptionButton
var effect_setting:CheckButton
var audio_setting:CheckButton
var audio_slider:HSlider
var audio_percent:Label
var sfx_enabled:bool=true
var sfx_volume:float=.65
var start_speed:OptionButton
var start_zoom:OptionButton
var settings_panel:VBoxContainer
var start_button:Button
var mode_buttons:Dictionary={}
var selected_mode:String="solo"
var current_mode:String="solo"
var campaign_active=false
var campaign_complete=false
var campaign_started_tick=0
var campaign:Dictionary={}
var chapters:Array=[]
var chapter_choice:OptionButton
var active_chapter:=0
var front
var next_chapter:Button
var last_mission_key=""
var resume_speed:float=1.
var open_flag=false
var prior_fps:=0
var last_update=0.
var campaign_status:Dictionary={}
var priority_choice:OptionButton
var priority_label:Label
var priority_resources:Array=["wood","boards","stone","clay","brick","grain","fish","water","iron","coal","bars","tools","soldier"]
var priority_names:Array=["Holz","Bretter","Stein","Lehm","Ziegel","Korn","Fisch","Wasser","Eisen","Kohle","Barren","Werkzeug","Soldaten"]

# Actual minimap, rendered as one color pixel per axial cell, then skewed to the
# same axial-world projection as the terrain. No unseen terrain is exposed.
class MapView extends Control:
	const HexGrid=preload("res://hex_grid.gd")
	var owner_game:Node3D
	var map_tex:ImageTexture
	var map_image:Image
	var map_size:int=0
	var last_key=""
	var time_left=0.
	var map_transform:=Transform2D.IDENTITY
	var last_focus=Vector3(INF,INF,INF)
	var last_camera_key=""
	var frame_color=Color("#b69a63")
	var own_color=Color("#c5ab68")
	var rival_color=Color("#a6494c")
	var hidden_color=Color("#151c1c")
	var neutral_color=Color("#516e52")
	var water_color=Color("#3a748a")
	var cliff_color=Color("#9a907a")
	var forest_color=Color("#344f3c")

	func _has_point(point:Vector2)->bool:
		return point.distance_to(size * 0.5) <= minf(size.x,size.y) * 0.5

	func _ready():
		custom_minimum_size=Vector2(202,202)
		mouse_filter=Control.MOUSE_FILTER_STOP
		tooltip_text="Minikarte · Gold = eigenes Gebiet · Rot = Gegner · Dunkel = unerforscht\nKlicken, um die Kamera dorthin zu bewegen."
		resized.connect(queue_redraw)

	func setup(g:Node3D):
		owner_game=g

	func map_color(p:Vector2i)->Color:
		var sim=owner_game.sim
		if not sim.tiles.has(p) or not sim.tiles[p].seen:return hidden_color
		var cell:Dictionary=sim.tiles[p]
		var side:int=sim.territory(p)
		if sim.occupied.has(p):return Color("#ff7b71") if sim.buildings[sim.occupied[p]].get("captured",false) else Color("#ffde8e")
		if sim.flags.has(p):return Color("#fff1ac")
		if sim.road_cells.has(p):return Color("#aa7846")
		var other=sim.rival()
		if other!=null and other.occupied.has(p):return Color("#ffde8e") if other.buildings[other.occupied[p]].get("captured",false) else Color("#ff7b71")
		if sim.enemy_posts.has(p):return Color("#ff7b71") if int(sim.enemy_posts[p].owner)==2 else Color("#ffde8e")
		if cell.water:return water_color
		if side==1:return own_color.lerp(forest_color,.38) if cell.trees>0 else own_color
		if side==2:return rival_color
		if cell.rock or float(cell.height)>1.2:return cliff_color
		return forest_color if cell.trees>0 else neutral_color

	func refresh():
		if owner_game==null or owner_game.sim==null or owner_game.sim.tiles.is_empty():return
		var sim=owner_game.sim
		map_size=int(sim.size)
		map_image=Image.create(map_size,map_size,false,Image.FORMAT_RGBA8)
		map_image.fill(hidden_color)
		for p in sim.tiles:
			# Only known cells receive an actual color; never infer unseen terrain.
			if sim.tiles[p].seen:map_image.set_pixel(p.x,p.y,map_color(p))
		if map_tex==null or map_tex.get_width()!=map_size:
			map_tex=ImageTexture.create_from_image(map_image)
		else:
			map_tex.update(map_image)
		last_key="%s:%s:%s"%[sim.get_instance_id(),sim.revision,sim.size]
		queue_redraw()

	func update_map(dt:float):
		if owner_game==null or owner_game.sim==null:return
		var sim=owner_game.sim
		time_left-=dt
		var key:="%s:%s:%s"%[sim.get_instance_id(),sim.revision,sim.size]
		if key!=last_key and (time_left<=0. or map_tex==null or map_size!=int(sim.size)):
			refresh();time_left=.8
		var cam_key:="%s:%s:%s"%[owner_game.focus,owner_game.zoom,owner_game.yaw]
		if cam_key!=last_camera_key:
			last_camera_key=cam_key;queue_redraw()

	func make_transform()->Transform2D:
		if map_size<=0:return Transform2D.IDENTITY
		var s:=minf((size.x-40.)/(map_size*1.5),(size.y-40.)/(map_size*.8660254))
		s=maxf(.01,s)
		var offset:=Vector2((size.x-map_size*1.5*s)*.5,(size.y-map_size*.8660254*s)*.5)
		return Transform2D(Vector2(s,0),Vector2(.5*s,.8660254*s),offset)

	func world_to_map(p:Vector3)->Vector2:
		var q:Vector2=HexGrid.fractional(Vector2(p.x,p.z))
		return map_transform* (q+Vector2(.5,.5))

	func _draw():
		preload("res://medallion.gd").rim(self,size*.5,size.x*.5)
		draw_circle(size*.5,size.x*.5-9,Color("#16222a"))
		if map_tex==null or map_size<=0:return
		map_transform=make_transform()
		draw_set_transform_matrix(map_transform)
		draw_texture_rect(map_tex,Rect2(Vector2.ZERO,Vector2(map_size,map_size)),false,Color.WHITE)
		draw_set_transform_matrix(Transform2D.IDENTITY)
		var points:=PackedVector2Array([map_transform*Vector2.ZERO,map_transform*Vector2(map_size,0),map_transform*Vector2(map_size,map_size),map_transform*Vector2(0,map_size),map_transform*Vector2.ZERO])
		draw_polyline(points,frame_color,1.3,true)
		if owner_game==null:return
		if owner_game.rival_controller.active:
			for battle in owner_game.rival_controller.battles:
				var point=battle.path.back()
				if not owner_game.sim.tiles[point].seen:continue
				var marker=world_to_map(owner_game.position_of(point))
				draw_circle(marker,5.,Color("#451d0d"))
				draw_circle(marker,3.4,Color("#ff692c"))
		var pos:=world_to_map(owner_game.focus)
		draw_circle(pos,5.,Color("#101a18"))
		draw_circle(pos,3.,Color("#fff6d0"))
		# Current camera orientation indicator in the actual game world.
		var dir:=Vector3(sin(owner_game.yaw),0,cos(owner_game.yaw))
		var end:=world_to_map(owner_game.focus-dir*minf(4.,float(owner_game.zoom)*.1))
		draw_line(pos,end,Color("#fff6d0"),2.,true)

	func focus_from_point(local_pos:Vector2)->bool:
		if owner_game==null or map_size<=0:return false
		var axial:=make_transform().affine_inverse()*local_pos
		if axial.x<0 or axial.y<0 or axial.x>=map_size or axial.y>=map_size:return false
		var p:=Vector2i(floori(axial.x),floori(axial.y))
		var world:=HexGrid.world(p)
		owner_game.focus=Vector3(world.x,0,world.y)
		owner_game.zoom_anchor_active=false
		owner_game.update_camera()
		queue_redraw()
		return true

	func _gui_input(event:InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
			if focus_from_point(event.position):accept_event()
		elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			if _has_point(event.position) and focus_from_point(event.position):accept_event()

func setup(owner:Node3D,show_initial:bool=true):
	game=owner
	name="MenuM7"
	layer=12
	campaign=JSON.parse_string(FileAccess.get_file_as_string("res://DATADAV/campaign.json"))
	chapters=[campaign]
	chapters.append_array(JSON.parse_string(FileAccess.get_file_as_string("res://DATADAV/chapters.json")))
	build_hud()
	build_menu()
	select_mode("solo")
	if show_initial:open_menu()
	else:menu_root.hide()

func skin(bg:Color=Color("#172422f0"),border:Color=Color("#887750"),pad:float=12.)->StyleBoxFlat:
	var s:=Ui.box(bg,border,pad,6,1)
	s.shadow_color=Color("#050d0c77");s.shadow_size=4;s.shadow_offset=Vector2(2,3)
	return s

func text(parent:Node,value:String,font_size:int=14,color:Color=PALE,wrap:bool=false)->Label:
	var l:=Label.new()
	l.text=value
	l.add_theme_font_size_override("font_size",font_size)
	l.add_theme_color_override("font_color",color)
	if wrap:l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
	return l

func button(parent:Node,value:String,fn:Callable)->Button:
	var b:=Button.new()
	b.text=value
	b.pressed.connect(fn)
	b.custom_minimum_size.y=34
	b.mouse_filter=Control.MOUSE_FILTER_STOP
	parent.add_child(b)
	return b

func option(parent:Node,values:Array)->OptionButton:
	var o:=OptionButton.new()
	for v in values:o.add_item(String(v))
	o.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(o)
	return o

func build_hud():
	hud_root=Control.new()
	hud_root.name="M8MapHUD"
	hud_root.theme=Ui.create()
	hud_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud_root.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(hud_root)
	minimap=MapView.new()
	hud_root.add_child(minimap)
	minimap.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	minimap.offset_left=-232
	minimap.offset_right=-30
	minimap.offset_top=-232
	minimap.offset_bottom=-30
	minimap.setup(game)
	var priorities:=HBoxContainer.new()
	hud_root.add_child(priorities)
	priorities.hide()
	priority_choice=option(priorities,priority_names)
	priority_choice.item_selected.connect(func(_i):update_priority())
	button(priorities,"Früher",func():change_priority(1))
	button(priorities,"Später",func():change_priority(-1))
	priority_label=text(priorities,"Transportpriorität: 0",11,MUTED)
	mission_panel=PanelContainer.new()
	hud_root.add_child(mission_panel)
	Info.center(mission_panel,380.)
	var mission_col:=VBoxContainer.new()
	mission_panel.add_child(mission_col)
	Info.bar(mission_col,"MISSIONSZIELE",func():mission_panel.hide())
	var goals:=Info.inset(mission_col)
	var header:=HBoxContainer.new()
	goals.add_child(header)
	text(header,"HAUPTMISSION",12,ACCENT).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	text(header,"STATUS",12,ACCENT)
	var goal:=HBoxContainer.new()
	goals.add_child(goal)
	goal_name=text(goal,"",16,PALE,true)
	goal_name.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	goal_status=text(goal,"",15,ACCENT)
	goal_progress=ProgressBar.new()
	goal_progress.custom_minimum_size.y=7
	goal_progress.show_percentage=false
	goal_progress.add_theme_stylebox_override("background",Ui.box(Color("#100c09"),Color("#60381b"),1,2))
	goal_progress.add_theme_stylebox_override("fill",Ui.box(Color("#d78b37"),Color("#ffcc69"),1,2))
	goals.add_child(goal_progress)
	goal_site=text(goals,"",13,PALE,true)
	var details:=Info.inset(mission_col)
	text(details,"BESCHREIBUNG",12,ACCENT)
	var scroll:=ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y=122
	details.add_child(scroll)
	mission_label=text(scroll,"",14,PALE,true)
	mission_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var controls:=Info.bar(mission_col,"")
	var voice=button(controls,"Vorlesen",func():
		game.council.narration=String(campaign.speaker)+". "+String(campaign.outro if campaign_complete else campaign.intro+" "+campaign.hint)
		game.council.speak()
	)
	controls.move_child(voice,1)
	voice.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	next_chapter=button(controls,"Weiter",advance_chapter)
	controls.move_child(next_chapter,2)
	next_chapter.hide()
	mission_panel.hide()
	goal_button=button(hud_root,"Missionsziele",func():
		if not mission_panel.visible:game.hud_m8.close_popups()
		mission_panel.visible=not mission_panel.visible
		if mission_panel.visible:mission_panel.move_to_front()
	)
	goal_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	goal_button.offset_left=-243
	goal_button.offset_right=-12
	goal_button.offset_top=51
	goal_button.offset_bottom=85
	goal_button.hide()
	create_ledger()
	story_strip()

class MentorPortrait extends Control:
	var view:SubViewport
	var realm:=""
	func _ready():
		var frame=Panel.new()
		add_child(frame)
		frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		frame.add_theme_stylebox_override("panel",Ui.box(Color("#241711"),Ui.GOLD,1.,6,1))
		view=SubViewport.new()
		view.own_world_3d=true
		view.size=Vector2i(210,240)
		view.transparent_bg=true
		view.render_target_update_mode=SubViewport.UPDATE_ONCE
		add_child(view)
		var tex=TextureRect.new()
		add_child(tex)
		tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT,Control.PRESET_MODE_MINSIZE,3)
		tex.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex.texture=view.get_texture()
		var camera=Camera3D.new()
		view.add_child(camera)
		camera.projection=Camera3D.PROJECTION_ORTHOGONAL
		camera.size=.47
		camera.position=Vector3(-.39,.80,1.34)
		camera.look_at(Vector3(0,.596,0))
		var sun=DirectionalLight3D.new()
		view.add_child(sun)
		sun.rotation_degrees=Vector3(-35,-30,0)
		var env=Environment.new()
		env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color=Color("#ffe3c3")
		env.ambient_light_energy=.62
		camera.environment=env
		select_realm("alpine")
	func select_realm(culture):
		if realm==culture or view==null:return
		realm=culture
		var prev=view.get_node_or_null("Speaker")
		if prev:
			view.remove_child(prev)
			prev.queue_free()
		var actor=preload("res://worker.gd").new()
		view.add_child(actor)
		actor.name="Speaker"
		actor.setup(culture,{"alpine":Color("#52733b"),"river":Color("#369cac"),"highland":Color("#605081")}[culture])
		actor.set_lod(1)
		view.render_target_update_mode=SubViewport.UPDATE_ONCE

func build_menu():
	menu_root=Control.new()
	menu_root.name="M8LocalLobby"
	menu_root.theme=Ui.create()
	menu_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu_root.mouse_filter=Control.MOUSE_FILTER_STOP
	add_child(menu_root)
	if DisplayServer.get_name()!="headless":
		var bridge_tex:Texture2D=load("res://bridge.jpg") if ResourceLoader.exists("res://bridge.jpg") else null
		var background:=TextureRect.new()
		var picture=Pack.asset("menu/background")
		if picture:background.texture=picture
		elif bridge_tex!=null:background.texture=ImageTexture.create_from_image(bridge_tex.get_image().get_region(Rect2i(0,29,1030,662)))
		var sheen:=ShaderMaterial.new()
		sheen.shader=preload("res://river_light.gdshader")
		if not picture:background.material=sheen
		background.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		background.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
		menu_root.add_child(background)
		background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		background.anchor_right=.808
	var veil:=ColorRect.new();veil.color=Color("#07131419")
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter=Control.MOUSE_FILTER_STOP
	menu_root.add_child(veil)
	var center:=CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.anchor_left=0.
	center.anchor_right=.6
	center.mouse_filter=Control.MOUSE_FILTER_IGNORE
	menu_root.add_child(center)
	menu_panel=PanelContainer.new()
	menu_panel.custom_minimum_size=Vector2(560,0)
	menu_panel.add_theme_stylebox_override("panel",skin(Color("#2d1b14f5"),Color("#dca96c"),14.))
	center.add_child(menu_panel)
	var col:=VBoxContainer.new();col.add_theme_constant_override("separation",10);menu_panel.add_child(col)
	var header:=HBoxContainer.new();col.add_child(header)
	var crest:=Crest.new();crest.custom_minimum_size=Vector2(60,58);header.add_child(crest)
	var headtext:=VBoxContainer.new();headtext.size_flags_horizontal=Control.SIZE_EXPAND_FILL;header.add_child(headtext)
	var title:=text(headtext,"SPIEL ERSTELLEN",26,ACCENT);title.add_theme_font_override("font",Ui.title_font())
	title.add_theme_stylebox_override("normal",Ui.box(Color("#963e1d"),Color("#e4b26a"),4,4))
	var sub:=text(headtext,"DREI REICHE   ◆   WERKSTATT",13,MUTED)
	world_preview=TextureRect.new()
	world_preview.custom_minimum_size=Vector2(82,82)
	world_preview.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	header.add_child(world_preview)
	world_preview.hide()
	button(header,"Vorschau",preview_map)
	edit_button=button(header,"Editor",edit_landscape)
	var rule:=ColorRect.new();rule.color=Color("#bd9d626f");rule.custom_minimum_size.y=1;col.add_child(rule)
	var modes:=HBoxContainer.new();col.add_child(modes)
	var group:=ButtonGroup.new()
	for pair in [["solo","Einzelspiel"],["skirmish","Gefecht"],["endless","Endlosspiel"],["campaign","Kampagne"]]:
		var mode:String=pair[0]
		var b:=button(modes,pair[1],func():select_mode(mode))
		b.toggle_mode=true;b.button_group=group;b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		mode_buttons[mode]=b
	chapter_choice=option(col,chapters.map(func(ch):return ch.chapter))
	chapter_choice.item_selected.connect(func(_index):select_mode("campaign"))
	mode_label=text(col,"",20,ACCENT)
	mode_label.add_theme_font_override("font",Ui.title_font())
	var story_row:=HBoxContainer.new()
	col.add_child(story_row)
	portrait=MentorPortrait.new();portrait.custom_minimum_size=Vector2(68,76);story_row.add_child(portrait);portrait.hide()
	description_label=text(story_row,"",14,PALE,true)
	description_label.custom_minimum_size.x=495
	var fields:=GridContainer.new();fields.columns=2;fields.add_theme_constant_override("h_separation",15);fields.add_theme_constant_override("v_separation",7);col.add_child(fields)
	text(fields,"Kultur",14,MUTED);culture_choice=option(fields,CULTURE_NAMES)
	text(fields,"Kartengröße",14,MUTED);size_choice=option(fields,["64 × 64","128 × 128","256 × 256"])
	text(fields,"Kartensamen",14,MUTED);seed_choice=SpinBox.new();seed_choice.min_value=1;seed_choice.max_value=999999;seed_choice.value=2026;seed_choice.size_flags_horizontal=Control.SIZE_EXPAND_FILL;fields.add_child(seed_choice)
	text(fields,"KI-Schwierigkeit",14,MUTED);difficulty_choice=option(fields,["Leicht","Normal","Schwer"]);difficulty_choice.select(1)
	text(fields,"Landschaft",14,MUTED)
	season=option(fields,["Sommer","Winter","Wechsel · 10 min"])
	var choices:=HBoxContainer.new()
	text(fields,"Spielregeln",14,MUTED)
	fields.add_child(choices)
	victory_rule=option(choices,["Sieg nach Punkten","Endlos"])
	fog_rule=option(choices,["Nebel an","Nebel aus"])
	seed_choice.value_changed.connect(func(_v):world_preview.hide())
	size_choice.item_selected.connect(func(_v):world_preview.hide())
	season.item_selected.connect(func(_v):world_preview.hide())
	text(fields,"Spielbeginn",14,MUTED)
	var options:=HBoxContainer.new()
	fields.add_child(options)
	start_speed=option(options,["Normal","Pausiert","Dreifach"])
	start_zoom=option(options,["Siedlung","Nah","Übersicht"])
	var reroll:=button(options,"Würfeln",func():seed_choice.value=randi_range(1,999999))
	reroll.tooltip_text="Neuen Kartensamen wählen"
	mode_buttons.campaign.pressed.connect(func():reroll.disabled=true)
	for key in ["solo","skirmish","endless"]:mode_buttons[key].pressed.connect(func():reroll.disabled=false)
	culture_summary=text(col,"",13,MUTED,true)
	culture_choice.item_selected.connect(func(_i):update_culture_summary())
	update_culture_summary()
	var actions:=HBoxContainer.new();col.add_child(actions)
	start_button=button(actions,"Welt starten",func():start_mode());start_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	button(actions,"Spiel laden",load_game_from_menu)
	button(actions,"Fortsetzen",close_menu)
	var settings_toggle:=button(col,"Anzeige und Einstellungen",func():settings_panel.visible=not settings_panel.visible)
	settings_toggle.hide()
	settings_panel=VBoxContainer.new();col.add_child(settings_panel)
	var sr:=HBoxContainer.new();settings_panel.add_child(sr)
	text(sr,"Grafik",14,MUTED);nature_setting=option(sr,["Flüssig","Ausgewogen","Detail"]);nature_setting.select(int(game.landscape.density))
	nature_setting.item_selected.connect(func(i):game.landscape.density=i;game.rebuild())
	text(sr,"Wetter",14,MUTED);weather_setting=option(sr,["Sonnig","Bewölkt","Regen"]);weather_setting.select(int(game.weather.mode))
	weather_setting.item_selected.connect(func(i):game.weather.set_mode(i);game.weather_choice.select(i))
	effect_setting=CheckButton.new();effect_setting.text="Sichtbare Wettereffekte";effect_setting.button_pressed=game.weather.effects;settings_panel.add_child(effect_setting)
	effect_setting.toggled.connect(func(on):game.weather.effects=on)
	audio_setting=CheckButton.new();audio_setting.text="Spielgeräusche (SFX)";audio_setting.set_pressed_no_signal(sfx_enabled);settings_panel.add_child(audio_setting)
	audio_setting.toggled.connect(func(on):set_audio_settings(on,sfx_volume))
	var audiorow:=HBoxContainer.new();settings_panel.add_child(audiorow)
	text(audiorow,"Lautstärke",13,MUTED)
	audio_slider=HSlider.new();audio_slider.min_value=0.;audio_slider.max_value=100.;audio_slider.step=5.;audio_slider.value=sfx_volume*100.;audio_slider.size_flags_horizontal=Control.SIZE_EXPAND_FILL;audiorow.add_child(audio_slider)
	audio_percent=text(audiorow,str(roundi(sfx_volume*100.))+" %",12,PALE)
	audio_slider.value_changed.connect(func(v):set_audio_settings(sfx_enabled,float(v)/100.))
	var pref:=HBoxContainer.new();settings_panel.add_child(pref)
	button(pref,"Zoom +",func():game.zoom_at(game.get_viewport().get_visible_rect().get_center(),.86))
	button(pref,"Zoom −",func():game.zoom_at(game.get_viewport().get_visible_rect().get_center(),1.16))
	text(pref,"Trackpad · + / − funktionieren im Spiel",11,MUTED)
	settings_panel.hide()
	action_label=text(col,"",12,ACCENT,true)
	front=preload("res://front.gd").new()
	menu_root.add_child(front)
	front.setup(self)
	button(col,"Zurück",front.home)

func select_mode(mode:String):
	if not mode_buttons.has(mode):return
	var prev_mode:=selected_mode
	selected_mode=mode
	if edit_button:edit_button.visible=mode=="solo"
	mode_buttons[mode].set_pressed_no_signal(true)
	var story:bool=mode=="campaign"
	portrait.visible=story
	world_preview.hide()
	victory_rule.disabled=mode!="skirmish"
	fog_rule.disabled=story
	chapter_choice.visible=story
	description_label.custom_minimum_size.x=415 if story else 495
	culture_choice.disabled=story
	size_choice.disabled=story
	seed_choice.editable=not story
	difficulty_choice.disabled=mode not in ["skirmish","endless"]
	match mode:
		"solo":
			mode_label.text="Freies Siedeln"
			description_label.text="Baue eine Sägerei und verbinde ihre Fahne mit dem Haupthaus. Träger laufen über das Wegenetz zu ihrem Einsatzort."
			start_button.text="Einzelspiel starten"
		"skirmish":
			mode_label.text="Lokales Gefecht"
			description_label.text="Sichere deine Grenze mit besetzten Wachgebäuden. Wähle beim Angriff die Truppenstärke und lasse eine Reserve zurück."
			start_button.text="Gefecht starten"
		"endless":
			mode_label.text="Endlosspiel"
			description_label.text="Unendliche Partie mit KI-Gegner, nachwachsenden Ressourcen, Ereignissen, steigender Herausforderung und automatischer Sicherung."
			start_button.text="Endlosspiel starten"
			victory_rule.select(1)
			if prev_mode!="endless" and size_choice.selected==0:size_choice.select(1)
		"campaign":
			var selected:Dictionary=chapters[chapter_choice.selected]
			portrait.select_realm(selected.culture)
			mode_label.text=String(selected.title)
			description_label.text=String(selected.speaker)+": „"+String(selected.intro)+"“"
			culture_choice.select(CULTURES.find(selected.culture));size_choice.select(SIZES.find(int(selected.size)));seed_choice.value=int(selected.seed)
			start_button.text="Mission starten"
	action_label.text=""
	update_culture_summary()

func start_mode(mode:String=""):
	if mode!="":select_mode(mode)
	if front.network.peer:front.network.stop()
	var kind:String=selected_mode
	var c:String=CULTURES[culture_choice.selected]
	var n:int=SIZES[size_choice.selected]
	var seed:int=int(seed_choice.value)
	var level:String=LEVELS[difficulty_choice.selected] if kind in ["skirmish","endless"] else ""
	if kind=="campaign":
		active_chapter=chapter_choice.selected
		campaign=chapters[active_chapter]
		c=String(campaign.culture);n=int(campaign.size);seed=int(campaign.seed);level=String(campaign.difficulty)
	if kind=="solo":landscape_brush.choose(c,n,seed)
	game.reset_world(c,seed,n,true,level,landscape_brush.origin if kind=="solo" else Vector2i(-1,-1))
	dialogue.hide()
	if kind=="skirmish":
		preload("res://realms.gd").state(game.sim).endless=bool(victory_rule.selected)
	if kind=="endless":
		preload("res://endless.gd").enable(game.sim,game.rival_controller)
	if kind=="solo":landscape_brush.apply(game.sim)
	var reveal=kind!="campaign" and fog_rule.selected==1
	if reveal:
		for tile in game.sim.tiles.values():tile.seen=true
		if game.rival_controller.active:
			for tile in game.rival_controller.ai.tiles.values():tile.seen=true
		game.sim.terrain_epoch+=1
	if season.selected==2:
		game.sim.set_meta("cycle",true)
		if game.rival_controller.active:game.rival_controller.ai.set_meta("cycle",true)
	if season.selected==1 or reveal or (kind=="solo" and not landscape_brush.edits.is_empty()):
		game.sim.set_meta("winter",season.selected==1)
		if game.rival_controller.active:game.rival_controller.ai.set_meta("winter",season.selected==1)
		game.rebuild()
	current_mode=kind
	campaign_active=kind=="campaign"
	goal_button.visible=campaign_active
	campaign_complete=false
	campaign_started_tick=int(game.sim.simulation_ticks)
	campaign_status={}
	last_mission_key=""
	resume_speed=[1.,0.,3.][start_speed.selected]
	game.zoom=[15.,10.,34.][start_zoom.selected]
	game.target_zoom=game.zoom
	game.update_camera()
	close_menu()
	game.current_speed=resume_speed
	game.status.text="Endlosspiel aktiv · Automatische Sicherung alle 5 Minuten" if kind=="endless" else "Baukatalog öffnen · Bauplatz wählen · Fahnen mit Wegen verbinden"
	if campaign_active:
		if DisplayServer.get_name()!="headless" and game.has_method("begin_chapter"):game.begin_chapter()
		mission_panel.hide()
		update_mission()
		narrate(false)
	else:mission_panel.hide()
	minimap.refresh()

func load_game_from_menu():
	var old_sim=game.sim
	game.load_saved_world()
	if game.sim!=old_sim:
		if front.network.peer:front.network.stop()
		# Integration restores campaign extra after loading before this returns.
		close_menu()
		minimap.refresh()
	else:
		action_label.text="Kein gültiger lokaler Spielstand gefunden."

func open_menu():
	if open_flag:return
	open_flag=true
	prior_fps=Engine.max_fps
	if DisplayServer.get_name()!="headless" and (prior_fps==0 or prior_fps>30):Engine.max_fps=30
	if game.has_method("box"):game.get_viewport().disable_3d=true
	resume_speed=float(game.current_speed)
	game.current_speed=0.
	hud_root.hide()
	menu_root.show()
	if game.has_method("box"):front.home()
	settings_panel.hide()
	nature_setting.select(int(game.landscape.density));weather_setting.select(int(game.weather.mode));effect_setting.set_pressed_no_signal(bool(game.weather.effects))
	refresh_audio_controls()
	# reflect current saved world on reopening unless the player changes controls.
	if not game.sim.tiles.is_empty() and selected_mode!="campaign":
		culture_choice.select(maxi(0,CULTURES.find(game.sim.culture)))
		size_choice.select(maxi(0,SIZES.find(int(game.sim.size))))
		seed_choice.value=int(game.sim.seed_value)
	update_culture_summary()

func close_menu():
	if front.network.screen.visible:
		front.network.hide_map()
		return
	if open_flag:
		game.current_speed=resume_speed
		Engine.max_fps=prior_fps
	open_flag=false
	if game.has_method("box"):game.get_viewport().disable_3d=false
	front.entered=true
	menu_root.hide()
	hud_root.show()

func is_open()->bool:return open_flag
func toggle_menu():
	if is_open():close_menu()
	else:open_menu()

# Persist campaign flags. No new save slot or external service is introduced.
func state()->Dictionary:
	return {"chapter":active_chapter,"music":front.music.enabled,"mode":current_mode,"campaign_active":campaign_active,"campaign_complete":campaign_complete,"started_tick":campaign_started_tick,"density":int(game.landscape.density),"sfx_enabled":sfx_enabled,"sfx_volume":sfx_volume}

func restore(data:Dictionary):
	active_chapter=clampi(int(data.get("chapter",0)),0,chapters.size()-1)
	chapter_choice.select(active_chapter)
	campaign=chapters[active_chapter]
	front.music.enable(bool(data.get("music",true)))
	campaign_active=bool(data.get("campaign_active",false))
	goal_button.visible=campaign_active
	mission_panel.hide()
	campaign_complete=bool(data.get("campaign_complete",false))
	campaign_started_tick=int(data.get("started_tick",0))
	selected_mode=String(data.get("mode","solo"))
	if not mode_buttons.has(selected_mode):selected_mode="solo"
	current_mode=selected_mode
	select_mode(selected_mode)
	var saved_density:int=clampi(int(data.get("density",game.landscape.density)),0,2)
	if int(game.landscape.density)!=saved_density:
		game.landscape.density=saved_density;game.rebuild()
	nature_setting.select(saved_density)
	set_audio_settings(bool(data.get("sfx_enabled",true)),float(data.get("sfx_volume",.65)))
	last_mission_key=""
	if campaign_active and not open_flag:update_mission()
	else:mission_panel.hide()

# Testable, receipt-backed mission. A full initial stock cannot win. Only actual
# production at a constructed and connected sawmill plus final HQ receipts counts.
func mission_metrics(sim)->Dictionary:
	var obj:Dictionary=campaign.objective
	var kind:String=obj.building
	var resource:String=obj.resource
	var amount:int=int(obj.amount)
	var connected=false
	var produced=0
	for b in sim.buildings.values():
		if b.type!=kind or not b.done:continue
		if sim.route(b.flag,sim.hq_flag).is_empty():continue
		connected=true
		var record:Dictionary=sim.production_ledger.get(b.id,{})
		produced+=int(record.get("output",{}).get(resource,0))
	if resource=="":
		var progress:=0
		for site in sim.buildings.values():
			if site.type!=kind or not site.done or sim.route(site.flag,sim.hq_flag).is_empty():continue
			match kind:
				"house":progress=int(preload("res://realms.gd").state(sim).people)
				"storage":progress=maxi(progress,mini(4,site.stock.get("boards",0))+mini(4,site.stock.get("stone",0)))
				"tower":progress=maxi(progress,int(site.occupied))
		return {"connected":connected,"produced":progress,"delivered":progress,"target":amount,"complete":connected and progress>=amount}
	var delivered=0
	for receipt in sim.receipts.values():
		if String(receipt.res)==resource and int(receipt.target)==int(obj.delivery_target) and int(receipt.tick)>=campaign_started_tick:
			delivered+=1
	return {"connected":connected,"produced":mini(amount,produced),"delivered":mini(amount,delivered),"target":amount,"complete":connected and produced>=amount and delivered>=amount}

func update_mission():
	goal_button.visible=campaign_active
	if not campaign_active:
		mission_panel.hide()
		return
	if campaign_complete and last_mission_key!="":return
	campaign_status=mission_metrics(game.sim)
	if campaign_status.complete:
		if not campaign_complete and game.has_method("finish_chapter") and DisplayServer.get_name()!="headless":
			game.finish_chapter(campaign.objective.building)
			narrate(true)
		campaign_complete=true
	var data_key:="%s:%s"%[campaign_status,campaign_complete]
	if data_key==last_mission_key:return
	last_mission_key=data_key
	goal_name.text=campaign.title
	var progress:="%d / %d"%[campaign_status.delivered,campaign_status.target]
	goal_button.text="Mission erfüllt  ·  Weiter" if campaign_complete else "Missionsziele   ·   "+progress
	goal_status.text="Erfüllt" if campaign_complete else progress
	goal_progress.max_value=campaign_status.target
	goal_progress.value=campaign_status.delivered
	goal_site.text=campaign.get("site","Sägewerk")+("  ·  Verbunden" if campaign_status.connected else "  ·  Bauen und anschließen")
	if campaign.objective.resource!="":goal_site.text+="\n%s hergestellt   %d    ·    Geliefert   %d"%[campaign.get("goods","Bretter"),campaign_status.produced,campaign_status.delivered]
	mission_label.text=campaign.outro if campaign_complete else campaign.intro+"\n\n"+campaign.hint
	next_chapter.visible=campaign_complete
	next_chapter.text="Nächstes Kapitel" if active_chapter+1<chapters.size() else "Zum Hauptmenü"

func advance_chapter():
	open_menu()
	if active_chapter+1<chapters.size():
		chapter_choice.select(active_chapter+1)
		select_mode("campaign")
		front.solo()

func update_priority():
	if priority_choice==null or priority_label==null or game==null or game.sim==null:return
	if not game.sim.has_method("adjust_priority"):
		priority_label.text="Transportpriorität: nicht verfügbar"
		return
	var res:String=priority_resources[priority_choice.selected]
	priority_label.text="Transportpriorität: %s"%int(game.sim.transport_priorities.get(res,0))

func change_priority(delta:int):
	if game==null or game.sim==null or not game.sim.has_method("adjust_priority"):return
	game.sim.adjust_priority(String(priority_resources[priority_choice.selected]),delta)
	update_priority()

func update(dt:float):
	if is_instance_valid(dialogue) and dialogue.visible and (Time.get_ticks_msec()>dialogue_until or not campaign_active or (game.has_method("box") and is_instance_valid(game.hud_m8.gallery))):dialogue.hide()
	if game==null or game.sim==null:return
	if not open_flag:
		minimap.update_map(dt)
		last_update+=dt
		if last_update>=.3:
			last_update=0.
			update_mission()
			update_priority()
			refresh_ledger()

func update_culture_summary():
	if culture_summary==null or culture_choice==null:return
	var profile:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://DATADAV/cultures.json"))
	culture_summary.text=str(profile[CULTURES[culture_choice.selected]].description)

# The sound controller owns actual playback. This menu publishes user choices
# through a signal so no UI node invents audio or accesses private state.
func set_audio_settings(enabled:bool,volume:float):
	sfx_enabled=enabled
	sfx_volume=clampf(volume,0.,1.)
	refresh_audio_controls()
	audio_changed.emit(sfx_enabled,sfx_volume)

func refresh_audio_controls():
	if audio_setting==null or audio_slider==null or audio_percent==null:return
	audio_setting.set_pressed_no_signal(sfx_enabled)
	audio_slider.set_value_no_signal(sfx_volume*100.)
	audio_slider.editable=sfx_enabled
	audio_percent.text=str(roundi(sfx_volume*100.))+" %"

class Crest extends Control:
	func _draw():
		var c:=size/2.
		var pts:=PackedVector2Array([c+Vector2(-24,-23),c+Vector2(24,-23),c+Vector2(21,8),c+Vector2(0,26),c+Vector2(-21,8)])
		draw_colored_polygon(pts,Color("#263b2f"))
		draw_polyline(PackedVector2Array([pts[0],pts[1],pts[2],pts[3],pts[4],pts[0]]),Color("#d9b66f"),2.,true)
		for i in range(3):
			var x:=c.x+float(i-1)*11.
			var h:=21. if i==1 else 15.
			var base:=c.y+10.
			draw_rect(Rect2(Vector2(x-4.5,base-h),Vector2(9.,h)),Color("#c6ae76"))
			for dx in [-4.5,1.5]:
				draw_rect(Rect2(Vector2(x+dx,base-h-4.),Vector2(3.,4.)),Color("#f0ddb0"))
		draw_line(c+Vector2(-17,11),c+Vector2(17,11),Color("#d9b66f"),1.4,true)

var ledger:PanelContainer
var stock_rows:Dictionary={}

func create_ledger():
	ledger=PanelContainer.new()
	hud_root.add_child(ledger)
	ledger.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	ledger.offset_left=-775
	ledger.offset_right=-288
	ledger.offset_top=-342
	ledger.offset_bottom=158
	ledger.add_theme_stylebox_override("panel",Ui.panel(15))
	var col:=VBoxContainer.new()
	ledger.add_child(col)
	var header:=HBoxContainer.new()
	col.add_child(header)
	text(header,"WAREN  ·  TRANSPORT",19,ACCENT).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	button(header,"Schließen",ledger.hide)
	var grid:=GridContainer.new()
	grid.columns=7
	grid.add_theme_constant_override("h_separation",10)
	col.add_child(grid)
	for caption in ["Ware","Lager","Auf Weg","Geliefert","Rang","",""]:
		text(grid,caption,12,ACCENT)
	for i in range(priority_names.size()):
		var key:String=priority_resources[i]
		text(grid,priority_names[i],13,PALE)
		var cells:Array=[]
		for j in range(4):
			var cell:=text(grid,"0",13,PALE)
			cell.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			cells.append(cell)
		stock_rows[key]=cells
		button(grid,"Früher",shift_goods.bind(i,1))
		button(grid,"Später",shift_goods.bind(i,-1))
	text(col,"Auf Weg zählt Waren an Fahnen und auf Trägern.\nHöhere Ränge werden zuerst abgeholt.",12,MUTED)
	ledger.hide()

func shift_goods(index:int,delta:int):
	priority_choice.select(index)
	change_priority(delta)
	refresh_ledger()

func refresh_ledger():
	if not is_instance_valid(ledger) or not ledger.visible:return
	var s=game.sim
	var moving:Dictionary={}
	for parcels in s.flags.values():
		for item in parcels:moving[item.res]=moving.get(item.res,0)+1
	for road in s.roads:
		for item in road.cargo:moving[item.res]=moving.get(item.res,0)+1
	var delivered:Dictionary={}
	for receipt in s.receipts.values():delivered[receipt.res]=delivered.get(receipt.res,0)+1
	for key in stock_rows:
		var row:Array=stock_rows[key]
		var values:=[s.stock.get(key,0),moving.get(key,0),delivered.get(key,0),s.transport_priorities.get(key,0)]
		for i in range(4):row[i].text=str(values[i])

var world_preview:TextureRect
var edit_button:Button
var victory_rule:OptionButton
var fog_rule:OptionButton
func preview_map():
	var s=preload("res://simulation.gd").new()
	var n:int=SIZES[size_choice.selected]
	var culture=CULTURES[culture_choice.selected]
	if selected_mode=="solo":landscape_brush.choose(culture,n,int(seed_choice.value))
	s.setup(culture,int(seed_choice.value),n,landscape_brush.origin if selected_mode=="solo" else Vector2i(-1,-1))
	if selected_mode=="solo":landscape_brush.apply(s)
	var img=Image.create(n,n,false,Image.FORMAT_RGBA8)
	for p in s.tiles:
		var t=s.tiles[p]
		var col=Color("#526f38").lerp(Color("#dbb677"),clampf(t.height,0.,1.))
		if season.selected==1:col=col.lerp(Color("#eceef2"),.8)
		if t.trees>0:col=Color("#294f39")
		if t.rock:col=Color("#888081")
		if t.water:col=Color("#246382")
		img.set_pixel(p.x,p.y,col)
	img.fill_rect(Rect2i(s.start.x-2,s.start.y-2,5,5),Color("#ffe393"))
	world_preview.texture=ImageTexture.create_from_image(img)
	world_preview.show()

var dialogue:PanelContainer
var speech:Label
var speaker_face:MentorPortrait
var dialogue_until:=0
var speaker_audio:=AudioStreamPlayer.new()
func story_strip():
	add_child(speaker_audio)
	dialogue=PanelContainer.new()
	dialogue.visibility_changed.connect(func():
		if not dialogue.visible:speaker_audio.stop())
	dialogue.add_theme_stylebox_override("panel",skin(Color("#211510f5"),Color("#c39049"),10.))
	hud_root.add_child(dialogue)
	dialogue.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	dialogue.offset_left=-430
	dialogue.offset_right=430
	dialogue.offset_top=-185
	dialogue.offset_bottom=-12
	var line:=HBoxContainer.new()
	dialogue.add_child(line)
	speaker_face=MentorPortrait.new()
	speaker_face.custom_minimum_size=Vector2(134,122)
	line.add_child(speaker_face)
	speech=text(line,"",16,PALE,true)
	speech.custom_minimum_size.x=580
	speech.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	button(line,"Weiter",func():dialogue.hide())
	dialogue.hide()
func narrate(outro:bool):
	if not is_instance_valid(dialogue):return
	speaker_face.select_realm(campaign.culture)
	speech.text=("Kapitel %d / %d   ·   "%[active_chapter+1,chapters.size()])+String(campaign.title).to_upper()+"   ◆   "+String(campaign.speaker)+"\n"+String(campaign.outro if outro else campaign.intro)
	dialogue_until=Time.get_ticks_msec()+clampi(speech.text.length()*65,9500,26000)
	speaker_audio.stop()
	var recording=Pack.asset("voice/%d/%s"%[active_chapter+1,"end" if outro else "start"])
	if recording and sfx_enabled and sfx_volume>0.:
		speaker_audio.stream=recording
		speaker_audio.volume_db=linear_to_db(sfx_volume)
		speaker_audio.play()
		dialogue_until=maxi(dialogue_until,Time.get_ticks_msec()+int(recording.get_length()*1000)+500)
	dialogue.modulate.a=0.
	dialogue.create_tween().tween_property(dialogue,"modulate:a",1.,.32)
	dialogue.show()

var landscape_brush=preload("res://map_brush.gd").new()
func edit_landscape():
	if selected_mode!="solo":return
	var sim=preload("res://simulation.gd").new()
	var n:int=SIZES[size_choice.selected]
	var culture=CULTURES[culture_choice.selected]
	var seed_id=int(seed_choice.value)
	landscape_brush.choose(culture,n,seed_id)
	sim.setup(culture,seed_id,n,landscape_brush.origin)
	
	var window:=Window.new()
	window.title="Landschaft · Freies Spiel"
	window.size=Vector2i(548,620)
	window.exclusive=true
	add_child(window)
	var col:=VBoxContainer.new()
	window.add_child(col)
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT,Control.PRESET_MODE_MINSIZE,12)
	var view:=TextureRect.new()
	view.custom_minimum_size=Vector2(520,520)
	view.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	view.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	col.add_child(view)
	var row:=HBoxContainer.new()
	col.add_child(row)
	var choices:=["Wald","Wiese","Fels","HQ"]
	var brush:=option(row,choices)
	var radius:=option(row,["1 Feld","7 Felder","19 Felder"])
	radius.select(1)
	var note:=text(col,"Startgebiet, Gewässer und Erz bleiben geschützt.",13)
	var redraw:=func():
		var img=Image.create(n,n,false,Image.FORMAT_RGBA8)
		for p in sim.tiles:
			var tile=sim.tiles[p]
			var key=(landscape_brush.edits if landscape_brush.allowed(sim,p) else {}).get(p,"Wald" if tile.trees else ("Fels" if tile.rock else "Wiese"))
			var c=Color({"Wald":"#245437","Fels":"#9d968c","Wiese":"#99b060"}[key])
			if tile.water:c=Color("#327cac")
			if tile.ore!="":c=Color("#744634")
			if Hex.distance(p,sim.start)<=4:c=Color("#f4cd60")
			img.set_pixel(p.x,p.y,c)
		view.texture=ImageTexture.create_from_image(img)
	redraw.call()
	view.gui_input.connect(func(event):
		if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
			var p:=Vector2i(event.position/view.size*n)
			if choices[brush.selected]=="HQ":
				if not Rect2i(8,8,n-16,n-16).has_point(p):
					note.text="HQ braucht acht Felder Abstand zum Kartenrand."
					return
				landscape_brush.origin=p
				sim.setup(culture,seed_id,n,p)
				note.text="HQ und Startrohstoffe versetzt. Speichern zum Übernehmen."
			else:landscape_brush.paint(sim,p,choices[brush.selected],radius.selected)
			redraw.call())
	button(row,"Zurücknehmen",func():landscape_brush.revert();redraw.call())
	button(row,"Standard",func():
		landscape_brush.origin=Vector2i(-1,-1)
		sim.setup(culture,seed_id,n)
		landscape_brush.edits.clear()
		landscape_brush.undo.clear()
		redraw.call())
	button(row,"Speichern",func():
		if landscape_brush.store():
			window.queue_free()
			preview_map()
		else:note.text="Karte konnte nicht gespeichert werden.")
	window.close_requested.connect(func():landscape_brush.map_key="";window.queue_free())
	window.popup_centered()

