extends Node
const Pack=preload("res://werkstatt.gd")
## A native compact in-game layout for the existing M7 controls.
## All original signals/callbacks are preserved; real sim states feed the compact HUD.
const Ui=preload("res://ui_theme_m8.gd")
const GOODS={"hammer":"Hammer","wood":"Holz","boards":"Bretter","stone":"Stein","clay":"Lehm","brick":"Ziegel","grain":"Korn","fish":"Fisch","water":"Wasser","iron":"Eisen","coal":"Kohle","bars":"Barren","tools":"Werkzeug","soldier":"Soldaten","food":"Nahrung","kilt":"Kilt","whisky":"Whisky","pig_live":"Schwein","preserved":"Pökelfleisch","sheep":"Schaf","leather":"Leder","weapons":"Waffen","shield":"Schilde","ox":"Ochsen","horn":"Horn","flour":"Mehl","pretzel":"Brezeln","bread":"Brot","beer":"Bier","milk":"Milch","cheese":"Käse","meat":"Fleisch","hide":"Felle","wool":"Wolle","gold":"Gold","coins":"Münzen","salt":"Salz","gemstone":"Edelstein","granite":"Granit","lumber":"Bauholz","cloth":"Tuch","armor":"Rüstung"}
const CORE_GOODS=["wood","boards","stone","clay","brick","grain","fish","water","iron","coal","bars","hammer","soldier"]
const CORE_COLORS={"hammer":"#e7d2a0","wood":"#b98b57","boards":"#dcb77d","stone":"#9ea6a1","clay":"#b77454","brick":"#be7861","grain":"#e6c46e","fish":"#80b7c8","water":"#6ba7c0","iron":"#a8b1ad","coal":"#888e8a","bars":"#d0d3c9","tools":"#b6b9b1","soldier":"#d4b68a"}
const CATEGORIES=["Klein","Mittel","Groß"]
const CAT_IDS=["small","medium","large"]
var game:Node3D
var root:Control
var left_panel:PanelContainer
var stock_panel:PanelContainer
var detail_panel:PanelContainer
var world_controls:VBoxContainer
var detail_head:Label
var culture_label:Label
var queue_label:Label
var history:VBoxContainer
var battle_label:Label
var category:OptionButton
var production_button:Button
var route_button:Button
var walk_button:Button
var walk_hint:Label
var speed_buttons:Array=[]
var stock_values:Dictionary={}
var clock_label:Label
var selected_category=0
var catalogue_key=""
var catalogue_count=-1
var next_update=0.
var expanded=false

# Draw original small geometric pictograms, not assets copied from any game.
class Glyph extends Control:
	var resource:String
	var tone:Color
	var badge:=false
	func _ready():
		custom_minimum_size=Vector2(20,18)
		mouse_filter=Control.MOUSE_FILTER_IGNORE
	func _draw():
		var ink:=Color("#1a2622")
		var c:=size/2.
		if badge:
			draw_circle(c,11.,Color("#c3904b"))
			draw_circle(c,10.,Color("#21130f"))
		var image=preload("res://wares.gd").icon(resource)
		if image:
			var side:=minf(size.x,size.y)
			draw_texture_rect(image,Rect2(c-Vector2.ONE*side*.5,Vector2.ONE*side),false)
			return
		if preload("res://tool_art.gd").LABELS.has(resource):
			preload("res://tool_art.gd").draw(self,c,resource)
			return
		match resource:
			"gemstone","salt":
				var tint:=Color("#4de6fb") if resource=="gemstone" else Color("#fff9e8")
				for x in [-4,3]:
					var pos:=c+Vector2(x,x*.45)
					draw_colored_polygon(PackedVector2Array([pos+Vector2(-4,1),pos+Vector2(1,-6),pos+Vector2(4,2),pos+Vector2(0,6)]),tint)
					draw_line(pos+Vector2(1,-5),pos+Vector2(0,5),tint.darkened(.4),1.5,true)
			"coal","granite","iron","clay","stone":
				var tint:=Color({"coal":"#403c48","granite":"#b98c84","iron":"#a68a72","clay":"#d47540","stone":"#9ea4a6"}[resource])
				for offset in [Vector2(-4,3),Vector2(4,3),Vector2(0,-3)]:
					draw_circle(c+offset,4.6,tint.darkened(.25))
					draw_circle(c+offset-Vector2(1,1),3.6,tint)
					draw_circle(c+offset-Vector2(2,2),1.3,Color("#ffb352") if resource=="iron" else tint.lightened(.42))
			"ox","pig_live","sheep":
				var tint:=Color({"ox":"#b37951","pig_live":"#ffa8a4","sheep":"#ffedcc"}[resource])
				for x in [-1,1]:
					draw_line(c+Vector2(4*x,-2),c+Vector2(8*x,-6),Color("#ffe9ab") if resource=="ox" else tint,3.,true)
				draw_circle(c,6.7,tint)
				draw_circle(c+Vector2(0,3),3.7,tint.darkened(.24))
				for x in [-1,1]:
					draw_circle(c+Vector2(3*x,-2),1.2,ink)
					draw_circle(c+Vector2(1.6*x,3),.8,ink)
			"whisky","preserved":
				draw_rect(Rect2(c+Vector2(-3,-8),Vector2(6,5)),Color("#c79c58"))
				draw_rect(Rect2(c+Vector2(-5,-4),Vector2(10,11)),Color("#ad5826") if resource=="whisky" else Color("#8d9544"))
				draw_rect(Rect2(c+Vector2(-4,-2),Vector2(8,5)),Color("#ffe9a8"))
			"cheese":
				draw_colored_polygon(PackedVector2Array([c+Vector2(-8,5),c+Vector2(4,-7),c+Vector2(8,-5),c+Vector2(8,6)]),Color("#ffd852"))
				for pt in [Vector2(4,-2),Vector2(-1,3),Vector2(6,4)]:draw_circle(c+pt,1.5,Color("#ca791b"))
			"kilt","hide","leather":
				draw_colored_polygon(PackedVector2Array([c+Vector2(-5,-7),c+Vector2(5,-7),c+Vector2(8,6),c+Vector2(-8,6)]),Color({"kilt":"#448e74","hide":"#d59260","leather":"#9a552d"}[resource]))
				for x in [-1,1]:draw_line(c+Vector2(x*2,-6),c+Vector2(x*3,6),ink,1.,true)
				draw_line(c+Vector2(-6,-3),c+Vector2(6,-3),Color("#ffce6d"),2.)
			"pretzel":
				for x in [-1,1]:
					draw_circle(c+Vector2(3*x,-1),4.8,Color("#eb9d43"),false,2.4,true)
					draw_line(c+Vector2(4*x,6),c+Vector2(-2*x,-3),Color("#ffbd61"),2.,true)
			"shield":
				draw_circle(c,7.,Color("#bd6134"))
				draw_circle(c,7.,Color("#ffc65b"),false,1.7,true)
				draw_circle(c,2.5,Color("#ddd4b5"))
			"ship":
				draw_line(c+Vector2(0,-8),c+Vector2(0,5),Color("#e7ad62"),1.8,true)
				draw_colored_polygon(PackedVector2Array([c+Vector2(1,-8),c+Vector2(7,1),c+Vector2(1,1)]),Color("#fff5c3"))
				draw_colored_polygon(PackedVector2Array([c+Vector2(-8,3),c+Vector2(8,3),c+Vector2(4,7),c+Vector2(-5,7)]),Color("#d78644"))
			"tree":
				draw_line(c,c+Vector2(0,8),Color("#d49459"),3.)
				for y in [-3,1,5]:
					draw_colored_polygon(PackedVector2Array([c+Vector2(-6,y),c+Vector2(0,y-6),c+Vector2(6,y)]),Color("#82c04a"))
			"weapons":
				for side in [-1,1]:
					draw_line(c+Vector2(-6*side,6),c+Vector2(6*side,-6),Color("#dfedf6"),2.3,true)
					draw_line(c+Vector2(-6*side,1),c+Vector2(-1*side,6),Color("#ebb74d"),2.,true)
			"wood":
				draw_rect(Rect2(c+Vector2(-7,-3),Vector2(12,7)),tone)
				draw_circle(c+Vector2(-6,0),4.,tone.lightened(.22))
				draw_circle(c+Vector2(-6,0),2.,tone.darkened(.28))
			"brick":
				for offset in [Vector2(-8,0),Vector2(1,0),Vector2(-4,-6)]:
					draw_rect(Rect2(c+offset,Vector2(8,5)),Color("#c86036"))
					draw_line(c+offset,c+offset+Vector2(7,0),Color("#ffb67c"),1.4)
			"bars":
				for y in [-5,1]:
					draw_colored_polygon(PackedVector2Array([c+Vector2(-8,y+5),c+Vector2(-5,y),c+Vector2(5,y),c+Vector2(8,y+5)]),Color("#aab5c5"))
					draw_line(c+Vector2(-5,y),c+Vector2(5,y),Color.WHITE,1.4)
			"boards":
				for i in range(3):
					var pos:=c+Vector2(-8.+float(i)*1.5,-5.+float(i)*3.)
					draw_rect(Rect2(pos,Vector2(13,4)),ink)
					draw_rect(Rect2(pos+Vector2(1,1),Vector2(11,2)),tone.lightened(float(i)*.08))
			"grain":
				draw_line(c+Vector2(0,7),c+Vector2(0,-7),tone,1.5,true)
				for i in range(3):
					draw_line(c+Vector2(0,4-i*4),c+Vector2(-5,-i*4),tone,2.,true)
					draw_line(c+Vector2(0,4-i*4),c+Vector2(5,-i*4),tone,2.,true)
			"fish":
				draw_colored_polygon(PackedVector2Array([c+Vector2(-8,0),c+Vector2(-3,-4),c+Vector2(4,-4),c+Vector2(9,0),c+Vector2(4,4),c+Vector2(-3,4)]),tone)
				draw_colored_polygon(PackedVector2Array([c+Vector2(-5,0),c+Vector2(-11,-5),c+Vector2(-11,5)]),tone)
				draw_circle(c+Vector2(5,-1),1.,ink)
			"water":
				draw_colored_polygon(PackedVector2Array([c+Vector2(0,-8),c+Vector2(5,-1),c+Vector2(6,3),c+Vector2(2,7),c+Vector2(-3,7),c+Vector2(-6,3),c+Vector2(-5,-1)]),tone)
			"bread","meat":
				draw_circle(c,8.,Color("#c87928") if resource=="bread" else Color("#bc4842"))
				for i in range(-1,2):
					draw_line(c+Vector2(-4,i*4+1),c+Vector2(4,i*4-1),Color("#ffe3a2"),1.7)
			"gold":
				for pos in [Vector2(-4,3),Vector2(3,2),Vector2(0,-4)]:
					draw_circle(c+pos,4.2,Color("#da8914"))
					draw_circle(c+pos-Vector2(1,1),2.9,Color("#ffe054"))
			"coins":
				for i in range(3):
					draw_circle(c+Vector2(i*4-4,2-i*2),5.,Color("#b87317"))
					draw_circle(c+Vector2(i*4-4,-i*2),4.,Color("#ffcc41"))
			"beer","milk":
				draw_rect(Rect2(c+Vector2(-6,-6),Vector2(11,14)),Color("#c78727") if resource=="beer" else Color("#f0dec7"))
				draw_circle(c+Vector2(6,0),4.,Color("#ffefc3"),false,1.5)
				draw_line(c+Vector2(-6,-6),c+Vector2(5,-6),Color("#ffefc3"),3.)
			"flour":
				draw_circle(c+Vector2(0,2),6.5,Color("#fff7dd"))
				draw_rect(Rect2(c+Vector2(-4,-7),Vector2(8,5)),Color("#dbb477"))
				draw_line(c+Vector2(-5,-3),c+Vector2(5,-3),Color("#915632"),2.)
			"wool":
				for i in range(3):draw_circle(c+Vector2(5-i*5,2-abs(i-1)*3),5.,Color("#faf1d4").darkened(i*.08))
			"tools","hammer":
				draw_line(c+Vector2(-5,7),c+Vector2(5,-6),Color("#bc8d59"),3.,true)
				draw_line(c+Vector2(0,-8),c+Vector2(9,-1),tone,4.,true)
			"soldier":
				draw_colored_polygon(PackedVector2Array([c+Vector2(-6,-6),c+Vector2(6,-6),c+Vector2(6,2),c+Vector2(0,8),c+Vector2(-6,2)]),tone)
				draw_line(c+Vector2(0,-4),c+Vector2(0,4),ink,1.4,true)
			_:
				draw_colored_polygon(PackedVector2Array([c+Vector2(-8,2),c+Vector2(-4,-6),c+Vector2(5,-5),c+Vector2(8,3),c+Vector2(2,7),c+Vector2(-6,6)]),tone)
				draw_line(c+Vector2(-3,-3),c+Vector2(4,-2),tone.lightened(.2),1.6,true)

func setup(owner:Node3D):
	game=owner
	if game.base_ui_layer==null:return
	# Existing panel remains attached, but only the original hidden stock label
	# and help fallback stay there. Reuse controls rather than changing callbacks.
	var old:=game.base_ui_layer.get_child(0) as PanelContainer
	if old==null:return
	var old_col:Node=game.catalogue_box.get_parent()
	var old_children:Array=old_col.get_children()
	var world_row:Node=game.culture_box.get_parent()
	var tool_row:Node=find_row(old_children,"Angriff")
	var zoom_row:Node=game.zoom_in_button.get_parent()
	var speed_row:Node=find_row(old_children,"Pause")
	var weather_row:Node=game.weather_choice.get_parent()
	var saves_row:Node=find_row(old_children,"Speichern")
	var nature_row:Node=null
	for child in old_children:
		if child is HBoxContainer:
			for item in child.get_children():
				if item is OptionButton and item.item_count>0 and item.get_item_text(0).begins_with("Natur:"):nature_row=child
	root=Control.new();root.name="M8MedievalHUD"
	root.theme=Ui.create()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter=Control.MOUSE_FILTER_IGNORE
	game.base_ui_layer.add_child(root)
	old.hide()
	ledger_tags=Control.new()
	ledger_tags.mouse_filter=Control.MOUSE_FILTER_IGNORE
	root.add_child(ledger_tags)
	build_left(world_row,tool_row,speed_row,weather_row,nature_row,saves_row,zoom_row)
	build_stock()
	build_detail()
	build_rings()
	root.add_child(troops)
	troops.setup(game.sim.military,close_popups)
	update(0.)

func find_row(nodes:Array,label:String)->Node:
	for n in nodes:
		if not n is HBoxContainer:continue
		for child in n.get_children():
			if child is Button and child.text==label:return n
	return null

func title(parent:Node,value:String,font_size:int=14)->Label:
	var label:=Label.new();label.text=value
	label.add_theme_font_override("font",Ui.title_font())
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",Ui.GOLD)
	parent.add_child(label)
	return label

func text(parent:Node,value:String,font_size:int=12,wrap:bool=false)->Label:
	var label:=Label.new();label.text=value
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",Ui.LIGHT)
	if wrap:label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label

func separator(parent:Node):
	var line:=ColorRect.new();line.color=Color("#aa935d80");line.custom_minimum_size.y=1
	line.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(line)

func move(node:Node,parent:Node):
	if node==null:return
	node.reparent(parent,false)
	if node is Control:
		node.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		node.show()

func make_button(parent:Node,label:String,callback:Callable)->Button:
	var b:=Button.new();b.text=label
	b.custom_minimum_size.y=27
	b.pressed.connect(callback)
	parent.add_child(b)
	return b

func build_left(world_row:Node,tool_row:Node,speed_row:Node,weather_row:Node,nature_row:Node,saves_row:Node,zoom_row:Node):
	left_panel=PanelContainer.new();left_panel.name="M8BuildPanel"
	left_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	left_panel.offset_left=10;left_panel.offset_top=0
	left_panel.custom_minimum_size.x=0
	left_panel.add_theme_stylebox_override("panel",Ui.panel(3.))
	root.add_child(left_panel)
	var col:=VBoxContainer.new();col.add_theme_constant_override("separation",5);left_panel.add_child(col)
	var top:=HBoxContainer.new()
	col.add_child(top)
	make_button(top," NACHRICHTEN ",func():toggle_pop(messages))
	make_button(top," MENÜ  ▾ ",func():toggle_pop(options))
	culture_label=text(col,"",12)
	culture_label.hide()
	view_choice=OptionButton.new()
	for mode in ["Ansicht  ·  Siedlung","Bauplätze anzeigen","Wirtschaft anzeigen","Militär anzeigen"]:view_choice.add_item(mode)
	view_choice.item_selected.connect(func(i):game.build_overlay.show_sites=i==1;next_update=0.)
	col.add_child(view_choice)
	category=OptionButton.new()
	for c in CATEGORIES:category.add_item(c)
	category.item_selected.connect(func(i):selected_category=i;refresh_catalogue(true))
	col.add_child(category)
	category.hide()
	game.catalogue_box.custom_minimum_size.x=0.
	move(game.catalogue_box,col)
	game.catalogue_box.hide()
	dispatch_choice=OptionButton.new()
	for amount_text in ["Alle Soldaten","1 Soldat","2 Soldaten","3 Soldaten","4 Soldaten"]:
		dispatch_choice.add_item(amount_text)
	dispatch_choice.item_selected.connect(func(i):game.troop_limit=i;game.attack_source=-1;game.status.text="Wachgebäude wählen")
	col.add_child(dispatch_choice)
	dispatch_choice.hide()
	split_toggle=CheckBox.new()
	split_toggle.text="Lange Wege unterteilen"
	split_toggle.toggled.connect(func(on):game.auto_split_roads=on)
	col.add_child(split_toggle)
	split_toggle.hide()
	if tool_row!=null:
		var tools:=GridContainer.new();tools.columns=2;col.add_child(tools);tools.hide()
		for child in tool_row.get_children():
			if child is Button:
				move(child,tools)
				actions[child.text]=child
				child.custom_minimum_size.y=27
		var reset:=make_button(tools,"Karte zentrieren",func():
			var w:Vector2=preload("res://hex_grid.gd").world(game.sim.start)
			game.focus=Vector3(w.x,0,w.y);game.zoom=15.;game.target_zoom=15.;game.zoom_anchor_active=false;game.update_camera())
		reset.tooltip_text="Kamera auf das Haupthaus zentrieren · Umschalt + F5–F8 speichert eine Ansicht, F5–F8 ruft sie auf"
	options=popup(Vector2(15,54))
	var settings:=column(options)
	make_button(settings,"Hauptmenü   ·   M",func():close_popups();game.menu_m7.open_menu())
	move(culture_label,settings)
	var nav:=HBoxContainer.new()
	settings.add_child(nav)
	move(game.zoom_in_button,nav)
	move(game.zoom_out_button,nav)
	if speed_row!=null:
		var speed_row_box:=HBoxContainer.new()
		settings.add_child(speed_row_box)
		for b in speed_row.get_children():
			if b is Button:
				move(b,speed_row_box)
				speed_buttons.append(b)
	if saves_row!=null:
		var sr:=HBoxContainer.new()
		settings.add_child(sr)
		for c in saves_row.get_children():
			move(c,sr)
			c.pressed.connect(func():toggle_pop(messages))
	make_button(settings,"Welt und Anzeige",func():world_controls.visible=not world_controls.visible;options.reset_size())
	world_controls=VBoxContainer.new()
	settings.add_child(world_controls)
	if world_row!=null:
		var grid:=GridContainer.new();grid.columns=2;world_controls.add_child(grid)
		for c in world_row.get_children():move(c,grid)
	move(game.ai_choice,world_controls)
	if weather_row!=null:
		move(game.weather_choice,world_controls)
		var wr:=HBoxContainer.new();world_controls.add_child(wr)
		for c in weather_row.get_children():move(c,wr)
	move(game.weather_label,world_controls)
	if nature_row!=null:
		for c in nature_row.get_children():move(c,world_controls)
	text(world_controls,"WASD Kamera · Q/E Drehen · T Gebäude · F Dorfrundgang\nP Produktion · Shift-Ziel Zusatzflaggen",11,true)
	world_controls.hide()

func build_stock():
	stock_panel=PanelContainer.new();stock_panel.name="M8ResourceBar"
	stock_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	stock_panel.offset_left=-403;stock_panel.offset_right=-10;stock_panel.offset_top=0
	stock_panel.add_theme_stylebox_override("panel",Ui.panel(7.))
	root.add_child(stock_panel)
	var col:=VBoxContainer.new();stock_panel.add_child(col)
	messages=popup(Vector2(12,54))
	var report:=column(messages)
	title(report,"Nachrichten",16)
	clock_label=text(report,"",13)
	game.status.custom_minimum_size.x=292
	game.status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	move(game.status,report)
	var grid:=HBoxContainer.new()
	col.add_child(grid)
	for res in CORE_GOODS:
		var chip:=PanelContainer.new()
		chip.add_theme_stylebox_override("panel",Ui.box(Color("#3c2618"),Color("#6f6547"),3.,3,1))
		chip.tooltip_text=String(GOODS[res])+" · tatsächlicher Lagerbestand"
		grid.add_child(chip)
		chip.visible=res in ["wood","boards","stone","grain","hammer","soldier"]
		var row:=HBoxContainer.new();chip.add_child(row)
		var glyph:=Glyph.new();glyph.resource=res;glyph.tone=Color(CORE_COLORS[res]);row.add_child(glyph)
		var amount:=text(row,"0",14)
		amount.add_theme_color_override("font_color",Color("#9be378"))
		amount.custom_minimum_size.x=23
		amount.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		stock_values[res]=amount
	queue_label=text(report,"",12)
	battle_label=text(report,"",12,true)
	battle_label.add_theme_color_override("font_color",Ui.GOLD)
	battle_label.hide()
	history=VBoxContainer.new()
	report.add_child(history)

func refresh_history():
	var recent:Array=[]
	var rival=game.rival_controller
	if rival.active:
		for i in range(rival.events.size()-1,-1,-1):
			var e:Dictionary=rival.events[i]
			if not e.has("map_x") or not e.has("map_y"):continue
			recent.append(e)
			if recent.size()==4:break
	var records:=[recent,game.sim.completions]
	if history.get_meta("recent",[])==records:return
	history.set_meta("recent",records.duplicate(true))
	for old in history.get_children():
		history.remove_child(old)
		old.queue_free()
	for e in recent:
		var cell:=Vector2i(e.map_x,e.map_y)
		var won:bool=(e.side==1)!=(e.type=="repelled")
		var action:String={"reclaim":"Rückeroberung","capture":"Eroberung","repelled":"Abwehr"}[e.type]
		var seconds:=int(e.tick)/10
		var button:=make_button(history,"%02d:%02d   %s · %s"%[seconds/60,seconds%60,action,"Sieg" if won else "Niederlage"],focus_report.bind(cell))
		button.tooltip_text="Schauplatz auf der Karte zeigen"

	for entry in game.sim.completions:
		var seconds:=int(entry.tick)/10
		var button:=make_button(history,"%02d:%02d   %s fertig"%[seconds/60,seconds%60,entry.label],focus_report.bind(entry.cell))
		button.tooltip_text="Bauplatz zeigen"

func focus_report(cell:Vector2i):
	game.stop_pan()
	game.zoom_anchor_active=false
	if not game.sim.tiles.has(cell):return
	game.focus=game.position_of(cell)
	game.focus.y=0.
	game.update_camera()
	messages.hide()

var card:VBoxContainer
var fields:Array=[]
var troops=preload("res://troop_window.gd").new()
var troops_button:Button
var roster:Label
var gauge:ProgressBar
var save_fire:Button
var tear:Button
var guard_row:HBoxContainer
var withdraw:Button
var reinforce:Button
var strength:Label
var stocks:HBoxContainer
var stock_slots:Array=[]
var orders:HBoxContainer

func build_card(col:VBoxContainer):
	card=VBoxContainer.new()
	col.add_child(card)
	roster=text(card,"",14)
	roster.add_theme_stylebox_override("normal",Ui.box(Color("#4c2819"),Color("#978351"),3.,4,1))
	roster.add_theme_color_override("font_color",Ui.GOLD)
	roster.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	roster.hide()
	var row:=HBoxContainer.new()
	card.add_child(row)
	for i in 3:
		var frame:=PanelContainer.new()
		row.add_child(frame)
		frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		frame.add_theme_stylebox_override("panel",Ui.box(Color("#241914"),Color("#906338"),4.,6,1))
		var stack:=column(frame)
		var header:=HBoxContainer.new()
		stack.add_child(header)
		var heading:=text(header,"",12)
		heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		heading.clip_text=true
		var icons:=HBoxContainer.new()
		header.add_child(icons)
		heading.add_theme_color_override("font_color",Ui.GOLD)
		var body:=text(stack,"",14,true)
		body.max_lines_visible=4
		body.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		fields.append([heading,body,icons])
		if i==0:
			stocks=HBoxContainer.new()
			stack.add_child(stocks)
			stocks.alignment=BoxContainer.ALIGNMENT_CENTER
			for n in 3:
				var slot=VBoxContainer.new()
				slot.custom_minimum_size.x=49
				stocks.add_child(slot)
				var glyph=Glyph.new()
				slot.add_child(glyph)
				glyph.custom_minimum_size=Vector2(35,34)
				var count=text(slot,"",13)
				count.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
				count.mouse_filter=Control.MOUSE_FILTER_IGNORE
				stock_slots.append([slot,glyph,count])
	gauge=ProgressBar.new()
	gauge.show_percentage=false
	gauge.custom_minimum_size.y=7
	gauge.add_theme_stylebox_override("background",Ui.box(Color("#140e09"),Color("#70502d"),2.,0))
	gauge.add_theme_stylebox_override("fill",Ui.box(Color("#73bc95"),Color("#bae5c3"),2.,0))
	card.add_child(gauge)
	guard_row=HBoxContainer.new()
	col.add_child(guard_row)
	withdraw=make_button(guard_row,"−  Abziehen",change_guards.bind(-1))
	strength=text(guard_row,"",14)
	strength.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	strength.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	strength.add_theme_color_override("font_color",Ui.GOLD)
	reinforce=make_button(guard_row,"+  Zubringen",change_guards.bind(1))
	guard_row.hide()
	orders=HBoxContainer.new()
	col.add_child(orders)
	orders.hide()
	card.hide()

func field(index:int,caption:String,value:String,items:Dictionary={}):
	if index==0:
		stocks.hide()
		fields[0][1].show()
		fields[0][2].show()
	var icons:HBoxContainer=fields[index][2]
	var keys:Array=items.keys().filter(func(k):return items[k]>0 and (CORE_COLORS.has(k) or preload("res://wares.gd").NAMES.has(k))).slice(0,3)
	if icons.get_meta("goods",[])!=keys:
		icons.set_meta("goods",keys)
		for child in icons.get_children():
			icons.remove_child(child)
			child.queue_free()
		for key in keys:
			var glyph:=Glyph.new()
			glyph.resource=key
			glyph.tone=Color(CORE_COLORS.get(key,"#e5bf7d"))
			icons.add_child(glyph)
	fields[index][0].text=caption
	fields[index][1].text=value
	fields[index][1].tooltip_text=value

func site_card(sim,b:Dictionary,d:Dictionary,connected:bool):
	roster.visible=b.type=="barracks" and b.done and not b.has("fire")
	if roster.visible:
		var stationed:Array=b.get("stationed",[])
		var parts:=PackedStringArray(["In der Kaserne   %d"%stationed.size()])
		for rank in range(1,int(sim.military.max_rank)+1):
			var count:=0
			for unit in stationed:
				if int(unit.rank)==rank:count+=1
			parts.append("Rang %d   %d"%[rank,count])
		if b.has("march_path"):parts.append("Unterwegs   1")
		roster.text="     •     ".join(parts)
	if sim.mine_ore(b.type)!="" and b.has("p"):
		roster.visible=true
		roster.text=deposit(b.p)
	var army:bool=sim.military.garrisons.has(b.type)
	var cycle:float=float(d.cycle)
	var status:String=sim.phase_name(b)
	if b.done:
		status="Verbunden" if connected else "Weg fehlt"
		if sim.mine_ore(b.type)!="" and b.has("p") and sim.tiles[b.p].reserve<=0:status="Erschöpft"
		elif b.get("paused",false):status="Pausiert"
		elif b.has("staff_path"):status="Fachkraft unterwegs"
		elif b.get("working",false):status="Ausbildung" if b.type=="barracks" else "In Betrieb"
		elif b.get("captured",false):status="Erobert"
	detail_head.text=String(d.name).to_upper()+"   ·   "+status
	var inventory:=formatted_goods(b.stock).replace(" · ","\n")
	var inbound:=formatted_goods(b.requested)
	if not b.done:
		field(0,"BAUKOSTEN",formatted_goods(d.cost),d.cost)
		field(1,"VOR ORT",inventory,b.stock)
		field(2,"ANLIEFERUNG",inbound+"\n"+("Bauarbeiter unterwegs" if b.has("crew_path") else ("Bauarbeiter vor Ort" if sim.crew.has(b.id) else "Wartet auf Bautrupp")))
	elif army:
		var guards:Array=b.get("garrison",[])
		var post_info:="%d von %d Soldaten"%[guards.size(),sim.military.garrisons[b.type].capacity]
		if not guards.is_empty():post_info+="\nVorne  %d / %d LP"%[guards[0].get("hp",sim.military.health),sim.military.health]
		var ranks:=PackedStringArray()
		for rank in range(1,int(sim.military.max_rank)+1):
			var count:=0
			for guard in guards:
				if int(guard.get("rank",1))==rank:count+=1
			ranks.append("Rang %d   %d"%[rank,count])
		roster.text="     •     ".join(ranks)
		roster.show()
		field(0,"BESATZUNG",post_info,{"soldier":guards.size()})
		field(1,"TRUPPEN",guard_status(b,connected))
		field(2,"SCHUTZ","Radius %s\n%s"%[sim.military.garrisons[b.type].radius,"Palisade" if b.get("fortified",false) else "Ohne Palisade"])
	elif not d.output.is_empty():
		var needs:Array=[]
		var recipe_lines:Array=[]
		for res in d.input:
			var have:=int(b.stock.get(res,0))
			if res=="food":
				for item in sim.industry.food_preference:have+=int(b.stock.get(item,0))
			var name_de:String=GOODS.get(res,res)
			needs.append("%s   %d / %d"%[name_de,have,d.storage])
			recipe_lines.append("%d × %s"%[d.input[res],name_de])
		field(0,"LAGER","\n".join(needs) if needs else inventory,d.input)
		if not d.input.is_empty() and d.input.size()<=3:
			stocks.show()
			fields[0][1].hide()
			fields[0][2].hide()
			for i in 3:
				var slot=stock_slots[i]
				slot[0].visible=i<d.input.size()
				if not slot[0].visible:continue
				var key=d.input.keys()[i]
				var have=0
				var coming=0
				for item in (sim.industry.food_preference if key=="food" else [key]):
					have+=int(b.stock.get(item,0))
					coming+=int(b.requested.get(item,0))
				slot[1].resource=key if key!="food" else "bread"
				slot[1].queue_redraw()
				slot[2].text="%d/%d"%[have,d.storage]
				slot[2].add_theme_color_override("font_color",Ui.GOLD if have>=d.input[key] else Color("#ff9782"))
				slot[0].tooltip_text="%s · %d unterwegs"%[GOODS.get(key,key),coming]
		var role:String=d.get("profession","")
		var activity:String="Unterwegs" if b.has("staff_path") else ("Vor Ort" if b.get("profession_tool",false) else "Wartet")
		if b.has("job"):activity={"work":"Bei der Arbeit","return":"Rückweg","out":"Unterwegs"}.get(b.job.phase,"Unterwegs")
		if recipe_lines.is_empty():field(1,"PERSONAL",role+" · "+activity+"\nZulauf "+inbound if role!="" else "Zulauf "+inbound)
		else:
			field(1,"PRO SOLDAT" if b.type=="barracks" else "PRO DURCHGANG","\n".join(recipe_lines))
			fields[0][1].tooltip_text="Unterwegs · "+inbound
		field(2,"AUSBILDUNG" if b.type=="barracks" else "ERZEUGNIS",("1 Soldat" if b.type=="barracks" and d.output.get("soldier",0)==1 else formatted_goods(d.output))+"\n"+("Rekrut unterwegs" if b.has("march_path") else "%.1f / %d s"%[b.progress,cycle])+("\n"+role+" · "+activity if role!="" and not recipe_lines.is_empty() else ""),d.output)
	else:
		field(0,"FUNKTION",d.description)
		field(1,"LAGER",inventory,b.stock)
		field(2,"UNTERWEGS",inbound,b.requested)
	gauge.visible=b.done and cycle>0 and not d.output.is_empty()
	gauge.value=100.*float(b.progress)/maxf(.01,cycle)
	tear.text="Abriss bestätigen" if game.removal_key==str([b.id,game.inspect_road,game.inspect_flag]) and Time.get_ticks_msec()<=game.removal_time else "Abreißen"
	tear.disabled=b.get("captured",false)

func build_detail():
	detail_panel=PanelContainer.new();detail_panel.name="M8DetailCard"
	detail_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	detail_panel.offset_left=-290;detail_panel.offset_right=290
	detail_panel.offset_top=-185;detail_panel.offset_bottom=-10
	detail_panel.add_theme_stylebox_override("panel",Ui.panel(9.))
	root.add_child(detail_panel)
	var col:=VBoxContainer.new();detail_panel.add_child(col)
	var band=preload("res://info_window.gd").Copper.new()
	band.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	col.add_child(band)
	var heading:=HBoxContainer.new()
	heading.custom_minimum_size.y=36
	band.add_child(heading)
	var endcap=Control.new()
	endcap.custom_minimum_size.x=15
	heading.add_child(endcap)
	detail_head=title(heading,"DETAILS",16)
	detail_head.add_theme_color_override("font_shadow_color",Color("#391406"))

	detail_head.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	navigation=HBoxContainer.new()
	heading.add_child(navigation)
	troops_button=make_button(navigation,"Ränge",func():
		close_popups()
		troops.site_id=game.inspect_building
		troops.show()
		update(1.)
	)
	make_button(navigation,"‹",cycle_building.bind(-1)).tooltip_text="Vorheriges Gebäude derselben Art"
	make_button(navigation,"›",cycle_building.bind(1)).tooltip_text="Nächstes Gebäude derselben Art"
	rotate_button=make_button(heading,"Drehen  T",func():actions["Drehen T"].pressed.emit())
	make_button(heading,"×",func():game.cancel_tool();next_update=0.)
	var cap=Control.new()
	cap.custom_minimum_size.x=14
	heading.add_child(cap)
	separator(col)
	var scroll:=ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size.y=85
	col.add_child(scroll)
	game.info.custom_minimum_size=Vector2.ZERO
	game.info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	game.info.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	game.info.add_theme_font_size_override("font_size",12)
	move(game.info,scroll)
	build_card(col)
	route_button=make_button(orders,"Weg zum Haupthaus planen",game.suggest_connection)
	route_button.hide()
	production_button=make_button(orders,"Produktion pausieren",toggle_production)
	production_button.hide()
	save_fire=make_button(orders,"Löschen und übernehmen",take_over)
	save_fire.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	save_fire.hide()
	tear=make_button(orders,"Abreißen",func():game.site_action(KEY_X);next_update=0.)
	tear.add_theme_color_override("font_color",Color("#ffb391"))
	for btn in [production_button,route_button,tear]:btn.size_flags_horizontal=Control.SIZE_EXPAND_FILL

func take_over():
	if game.rescue_target<0:return
	var message:String=game.sim.rescue(game.rescue_target)
	if message=="Gebäude gerettet":
		game.cancel_tool()
		game.inspect_building=game.sim.next_id-1
	game.action_notice=message
	game.notice_end=Time.get_ticks_msec()+2500
	next_update=0.

func toggle_production():
	if game.selection!="inspect" or not game.sim.buildings.has(game.inspect_building):return
	var b:Dictionary=game.sim.buildings[game.inspect_building]
	if b.has("fire") or not b.done or float(game.sim.catalogue[b.type].cycle)<=0:return
	b.paused=not b.get("paused",false)
	game.status.text="Produktion pausiert" if b.paused else "Produktion läuft"
	refresh_details()

func refresh_catalogue(force:bool=false):
	if game==null or game.sim==null or category==null or game.sim.catalogue.is_empty():return
	var key:="%s:%s:%s:%s"%[game.sim.get_instance_id(),game.sim.seed_value,game.sim.culture,selected_category]
	var box:OptionButton=game.catalogue_box
	if not force and key==catalogue_key and catalogue_count==box.item_count:return
	catalogue_key=key
	var before:String=game.selection
	box.clear();box.add_item("Gebäude auswählen");box.set_item_metadata(0,"inspect")
	var chosen:=0
	
	for id in game.sim.catalogue:
		if id=="hq":continue
		var d:Dictionary=game.sim.catalogue[id]
		box.add_item(String(d.name)+(" [geplant]" if not d.enabled else ""))
		var i:=box.item_count-1
		box.set_item_metadata(i,id);box.set_item_disabled(i,not d.enabled)
		if id==before:chosen=i
	box.select(chosen)
	catalogue_count=box.item_count
	if force and game.sim.catalogue.has(before) and chosen==0:
		game.selection="inspect";game.road_path.clear();game.last_hover=Vector2i(-200,-200)

func formatted_goods(values:Dictionary)->String:
	var lines:Array=[]
	for res in values:
		var count:int=int(values[res])
		if count>0:lines.append("%s %d"%[GOODS.get(res,String(res)),count])
	return "—" if lines.is_empty() else " · ".join(lines)

func refresh_details():
	if game==null or game.sim==null:return
	var sim=game.sim
	navigation.visible=game.selection=="inspect" and sim.buildings.has(game.inspect_building)
	route_button.hide()
	production_button.hide()
	if sim.catalogue.has(game.selection) and game.selection!="hq":
		var d:Dictionary=sim.catalogue[game.selection]
		detail_head.text="BAUPLAN · "+String(d.name)
		game.info.text="Kosten: %s\nBedarf: %s\nErzeugnis: %s\n%s\nBeruf: %s · Werkzeug: %s\nLeistung: %s%% · Lager: %s je Ware"%[formatted_goods(d.cost),formatted_goods(d.input),formatted_goods(d.output),d.description,d.get("profession","—"),d.get("tool","—"),d.get("productivity",100),d.get("storage",0)]
		return
	if game.selection=="inspect" and sim.buildings.has(game.inspect_building):
		var b:Dictionary=sim.buildings[game.inspect_building]
		var d:Dictionary=sim.catalogue[b.type]
		var connected:bool=b.id==1 or not sim.route(b.flag,sim.hq_flag).is_empty()
		route_button.visible=not connected
		detail_head.text=String(d.name).to_upper()+" · "+sim.phase_name(b)
		game.info.text=("Verbunden" if connected else "Keine Verbindung")+"\n"
		game.info.text+="Vorrat: "+formatted_goods(sim.stock if b.id==1 else b.stock)+"\n"
		game.info.text+="Unterwegs: "+formatted_goods(b.requested)+"\nAusstehend: "+formatted_goods(b.get("waiting",{}))+"\n"
		if b.done:
			if b.has("march_path"):game.info.text+=("Rekrut auf dem Weg zum Haupthaus\n" if b.march_home else "Soldat unterwegs\n")
			if b.has("staff_path"):game.info.text+="Fachkraft vom Haupthaus unterwegs\n"
			game.info.text+="Ein: "+formatted_goods(d.input)+"\nAus: "+formatted_goods(d.output)+"\n"
			if b.get("job",{})!={}:game.info.text+="Arbeit: "+String(b.job.phase)+"\n"
			if sim.military.garrisons.has(b.type):game.info.text+="Besatzung: %d / %d\n"%[b.get("garrison",[]).size(),int(sim.military.garrisons[b.type].capacity)]
			if float(d.cycle)>0:
				production_button.show()
				production_button.text="Produktion fortsetzen" if b.get("paused",false) else "Produktion pausieren"
		if not b.done:
			if b.has("crew_path"):game.info.text+="Bauarbeiter vom Haupthaus unterwegs\n"
			elif not sim.crew.has(b.id):game.info.text+="Wartet auf Weg oder Hammer\n"
			else:game.info.text+="Bauphase: "+sim.phase_name(b)+"\n"
		return
	if game.selection=="road" or game.inspect_road>=0:detail_head.text="WEG & TRANSPORT"
	elif game.selection=="flag" or sim.flags.has(game.inspect_flag):detail_head.text="FLAGGE & WAREN"
	elif game.selection=="attack":detail_head.text="MILITÄR"
	else:detail_head.text="DETAILS"

func update(dt:float):
	if game==null or root==null or game.sim==null or game.sim.tiles.is_empty():return
	if view_choice.selected>=2 or ledger_tags.visible:update_labels()
	dispatch_choice.visible=true
	split_toggle.visible=game.selection=="road"
	if is_instance_valid(walk_button):
		var net:bool=game.has_method("is_network_game") and game.is_network_game()
		var walking:bool=game.has_method("is_walk_mode") and game.is_walk_mode()
		walk_button.disabled=net
		walk_button.text="Übersicht · F" if walking else "Dorfrundgang · F"
		walk_button.tooltip_text="Im Netzwerkspiel deaktiviert" if net else "Zwischen Übersicht und Dorfrundgang wechseln (F)"
	if is_instance_valid(walk_hint):
		var walking_now:bool=game.has_method("is_walk_mode") and game.is_walk_mode()
		walk_hint.visible=walking_now
		if walking_now and is_instance_valid(game.player_avatar):
			walk_hint.text=game.player_avatar.hud_hint_text()
	if game.menu_m7.is_open() and (troops.visible or game.menu_m7.mission_panel.visible or options.visible or messages.visible or is_instance_valid(gallery)):close_popups()
	next_update-=dt
	if next_update>0.:return
	next_update=.22
	update_shortage()
	if is_instance_valid(gallery) or game.menu_m7.ledger.visible:
		# Long advanced controls must never obscure the actual selected-building card.
		detail_panel.hide()
	else:detail_panel.visible=game.selection!="inspect" or game.inspect_building>=0 or game.inspect_road>=0 or game.sim.flags.has(game.inspect_flag) or game.info.text!=""
	refresh_catalogue()
	var sim=game.sim
	var c:String=sim.culture
	culture_label.text=String(game.names.get(c,c))+" · "+str(sim.size)+" × "+str(sim.size)
	clock_label.text="%02d:%02d · %s"%[int(game.weather.hour),int(fmod(game.weather.hour,1.)*60.),game.weather.LABELS[int(game.weather.mode)]]
	for res in stock_values:stock_values[res].text=str(int(sim.stock.get(res,0)))
	var queued:=0;var waiting:=0
	for p in sim.flags:queued+=sim.flags[p].size()
	for r in sim.roads:
		if String(r.state).begins_with("waiting"):waiting+=1
	queue_label.text="Flaggenwaren %d   ·   Rückstau %d   ·   Bauarbeiter %d / %d"%[queued,waiting,sim.crew.size(),sim.builder_capacity()]
	if messages.visible:refresh_history()
	battle_label.text=military_report()
	battle_label.visible=not battle_label.text.is_empty()
	for i in range(speed_buttons.size()):
		speed_buttons[i].modulate=Color.WHITE if float([0,1,2,3][mini(i,3)])==float(game.current_speed) else Color("#abb8a7")
	if game.inspect_building>0 and not sim.buildings.has(game.inspect_building):game.cancel_tool()
	refresh_details()
	refresh_ring()
	refresh_attack()
	refresh_guards()
	if troops.visible or game.menu_m7.mission_panel.visible:
		detail_panel.hide()
		hint.hide()

var gallery:PanelContainer
var preview_card:PanelContainer
var stock_note:Label
var preview_cost:Dictionary={}

func update_shortage():
	if not is_instance_valid(stock_note):return
	var missing:Dictionary={}
	for item in preview_cost:
		var gap:int=int(preview_cost[item])-int(game.sim.stock.get(item,0))
		if gap>0:missing[item]=gap
	stock_note.text="Im Hauptquartier vorhanden" if missing.is_empty() else "Im HQ fehlt  ·  "+formatted_goods(missing)
	stock_note.modulate=Color("#bde68b") if missing.is_empty() else Color("#ffad75")
var restore_sites:=false
func hide_recipe():
	stock_note=null
	if is_instance_valid(game.build_overlay):game.build_overlay.preview_plan=""
	if is_instance_valid(preview_card):
		preview_card.hide()
		preview_card.queue_free()
	preview_card=null

func recipe_row(parent,heading,goods):
	var row:=HBoxContainer.new()
	parent.add_child(row)
	row.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var name_label=text(row,heading,13)
	name_label.custom_minimum_size.x=89
	name_label.add_theme_color_override("font_color",Ui.GOLD)
	name_label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	if goods.is_empty():
		text(row,"—",13).mouse_filter=Control.MOUSE_FILTER_IGNORE
	for res in goods:
		var icon=Glyph.new()
		icon.resource=res
		icon.tone=Color(CORE_COLORS.get(res,"#d4b37b"))
		row.add_child(icon)
		var count=text(row,str(int(goods[res]))+" "+GOODS.get(res,res),13)
		count.mouse_filter=Control.MOUSE_FILTER_IGNORE

func recipe(card,texture,d):
	if not is_instance_valid(gallery) or not gallery.is_visible_in_tree() or not card.is_visible_in_tree():return
	hide_recipe()
	game.build_overlay.preview_plan=String(card.name).trim_prefix("Plan_")
	preview_card=PanelContainer.new()
	root.add_child(preview_card)
	preview_card.name="Bauinfo"
	preview_card.mouse_filter=Control.MOUSE_FILTER_IGNORE
	preview_card.add_theme_stylebox_override("panel",Ui.panel(11))
	var row=HBoxContainer.new()
	row.mouse_filter=Control.MOUSE_FILTER_IGNORE
	preview_card.add_child(row)
	var pic:=TextureRect.new()
	pic.texture=texture
	pic.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.custom_minimum_size=Vector2(122,98)
	pic.mouse_filter=Control.MOUSE_FILTER_IGNORE
	row.add_child(pic)
	var col=VBoxContainer.new()
	row.add_child(col)
	col.mouse_filter=Control.MOUSE_FILTER_IGNORE
	title(col,d.name.to_upper(),17).mouse_filter=Control.MOUSE_FILTER_IGNORE
	recipe_row(col,"Baukosten",d.cost)
	preview_cost=d.cost
	stock_note=text(col,"",13)
	stock_note.mouse_filter=Control.MOUSE_FILTER_IGNORE
	update_shortage()
	recipe_row(col,"Benötigt",d.input)
	recipe_row(col,"Produziert",d.output)
	var lines:=PackedStringArray([""])
	for word in String(d.description).split(" "):
		if lines[-1].length()+word.length()>40:lines.append("")
		lines[-1]+=word+" "
	var desc=text(col,"\n".join(lines),12)
	desc.custom_minimum_size.x=304
	desc.mouse_filter=Control.MOUSE_FILTER_IGNORE
	preview_card.reset_size()
	var a=card.get_global_rect().get_center()
	preview_card.position=Vector2(clampf(a.x-preview_card.size.x*.5,8,root.size.x-preview_card.size.x-8),maxf(48.,gallery.position.y-preview_card.size.y-6))

var attack_row:HBoxContainer
var strike:Button
var sources:OptionButton
var source_list:Array=[]
var dispatch_choice:OptionButton
var split_toggle:CheckBox

var site_cell:=Vector2i(-1,-1)
func close_gallery():
	site_cell=Vector2i(-1,-1)
	hide_recipe()
	if is_instance_valid(gallery):
		game.build_overlay.show_sites=restore_sites
		gallery.hide()
		gallery.queue_free()
	gallery=null

const SHORT_PLANS={
	"Werkzeugschmiede":"Werkzeug","Waffenschmiede":"Waffen","Bogenmacher":"Bögen",
	"Armbrustmacher":"Armbrüste","Münzprägerei":"Münzhaus","Brezelbäckerei":"Brezeln",
	"Ziegelbrennerei":"Ziegelei","Bewässerungsstation":"Bewässerung","Geologenzelt":"Geologen",
	"Eisenschmelze":"Schmelze","Edelsteinbergwerk":"Edelsteine","Schweinehof":"Schweine",
	"Ochsenstall":"Ochsen"
}
func size_tab(kind:String)->int:
	return 0 if kind=="mine" else CAT_IDS.find(kind)

func open_gallery(tab:int=0,cell:=Vector2i(-1,-1)):
	close_popups()
	close_gallery()
	detail_panel.hide()
	site_cell=cell
	restore_sites=game.build_overlay.show_sites
	game.build_overlay.show_sites=true
	selected_category=tab
	category.select(tab)
	refresh_catalogue(true)
	gallery=PanelContainer.new()
	root.add_child(gallery)
	gallery.add_theme_stylebox_override("panel",Ui.panel(8))
	gallery.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	var half:=minf(468.,root.get_viewport().get_visible_rect().size.x*.5-284.)
	gallery.offset_left=-half
	gallery.offset_right=half
	gallery.offset_top=-240
	gallery.offset_bottom=-8
	var col:=VBoxContainer.new()
	gallery.add_child(col)
	var row:=HBoxContainer.new()
	col.add_child(row)
	var heading=title(row,"  BAUEN",16)
	heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	heading.add_theme_stylebox_override("normal",Ui.box(Color("#913719"),Color("#d4944c"),3,4))
	for n in CATEGORIES.size():
		var button:=make_button(row,CATEGORIES[n],open_gallery.bind(n,cell))
		button.toggle_mode=true
		if cell.x>=0:
			button.disabled=true
			for key in game.sim.catalogue:
				if key!="hq" and game.sim.catalogue[key].enabled and size_tab(game.sim.build_class(key))==n and game.sim.placement(key,cell,game.rotation_index)=="":
					button.disabled=false
					break
		button.custom_minimum_size.x=76
		button.add_theme_stylebox_override("pressed",Ui.box(Color("#843719"),Color("#ebba67"),3,4,2))
		button.button_pressed=n==tab
		button.name="Size_"+str(n)
	make_button(row,"Schließen",close_gallery)
	var grid:=GridContainer.new()
	grid.name="Plans"
	grid.size_flags_vertical=Control.SIZE_EXPAND_FILL
	col.add_child(grid)
	var footer:=text(col,"T dreht den Plan   ·   Rechtsklick bricht ab",14)
	if cell.x>=0:footer.text=deposit(cell) if deposit(cell)!="" else "Bauplatz gewählt · Gebäude anklicken zum Bauen"
	footer.clip_text=true
	footer.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var box:OptionButton=game.catalogue_box
	var entries:Array=[]
	for i in range(1,box.item_count):
		if box.is_item_disabled(i):continue
		var key:String=box.get_item_metadata(i)
		var kind:String=game.sim.build_class(key)
		if size_tab(kind)!=tab:continue
		if cell.x>=0 and game.sim.placement(key,cell,game.rotation_index)!="":continue
		var info:Dictionary=game.sim.catalogue[key]
		entries.append({"index":i,"sort":str(CAT_IDS.find(kind))+str(info.get("group",""))+info.name})
	entries.sort_custom(func(a,b):return a.sort<b.sort)
	var rows:=2
	grid.columns=maxi(1,ceili(entries.size()/float(rows)))
	half=minf(half,maxf(224.,grid.columns*39.+14.))
	gallery.offset_left=-half
	gallery.offset_right=half
	for entry in entries:
		var i:int=entry.index
		var id:String=box.get_item_metadata(i)
		var d:Dictionary=game.sim.catalogue[id]
		var card:=Button.new()
		card.name="Plan_"+id
		card.custom_minimum_size=Vector2(46,56)
		card.add_theme_stylebox_override("normal",Ui.box(Color("#140e0b"),Color("#966037"),2.,3,2))
		card.add_theme_stylebox_override("hover",Ui.box(Color("#1c6448"),Color("#ffda79"),1.,4,2))
		card.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		card.size_flags_vertical=Control.SIZE_EXPAND_FILL
		card.tooltip_text=d.name+" · "+formatted_goods(d.cost)
		var summary:String=d.name+"   ·   "+CATEGORIES[size_tab(game.sim.build_class(id))]+"   ·   "+formatted_goods(d.cost)
		card.mouse_entered.connect(func():footer.text=summary)
		card.focus_entered.connect(func():footer.text=summary)
		grid.add_child(card)

		card.pressed.connect(choose_plan.bind(i))
		var content:=VBoxContainer.new()
		card.add_child(content)
		content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT,Control.PRESET_MODE_MINSIZE,2)
		content.mouse_filter=Control.MOUSE_FILTER_IGNORE
		var image:=TextureRect.new()
		content.add_child(image)
		image.mouse_filter=Control.MOUSE_FILTER_IGNORE
		image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		image.size_flags_vertical=Control.SIZE_EXPAND_FILL
		var icon=Pack.asset("icon/"+id)
		image.texture=icon if icon else portrait_texture(id)
		card.mouse_entered.connect(recipe.bind(card,image.texture,d))
		card.mouse_exited.connect(hide_recipe)
		card.focus_entered.connect(recipe.bind(card,image.texture,d))
		card.focus_exited.connect(hide_recipe)
		var symbol:String=String(d.output.keys()[0]) if not d.output.is_empty() else ""
		if id in ["guardhut","tower","fortress","scouttower"]:symbol="soldier"
		if id in ["port","shipyard"]:symbol="ship"
		if id=="forester":symbol="tree"
		if id=="geo":symbol="tools"
		if symbol!="":
			var badge:=Glyph.new()
			badge.badge=true
			badge.resource=symbol
			badge.tone=Color(CORE_COLORS.get(symbol,{"coal":"#625d67","iron":"#aab7bf","gemstone":"#54dbed","granite":"#af9581","salt":"#eee5d9","soldier":"#e54c27","pig_live":"#ffc0a6"}.get(symbol,"#ddb066")))
			card.add_child(badge)
			badge.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
			badge.offset_left=-25
			badge.offset_top=-25
			badge.offset_bottom=-3
			badge.offset_right=-3
		card.accessibility_name=d.name
		card.focus_mode=Control.FOCUS_ALL

func choose_plan(i:int):
	var target:=site_cell
	game.cancel_tool()
	game.catalogue_box.select(i)
	game.catalogue_box.item_selected.emit(i)
	close_gallery()
	if target.x>=0:game.click(target)
	refresh_details()

func portrait_texture(id:String,host:Node=null)->Texture2D:
	var view:=SubViewport.new()
	view.size=Vector2i(192,180) if host==null else Vector2i(264,164)
	view.own_world_3d=true
	view.transparent_bg=true
	view.render_target_update_mode=SubViewport.UPDATE_ONCE
	(gallery if host==null else host).add_child(view)
	var model=game.m8_buildings.instantiate(game,view_root(view),{"type":id,"rot":0,"id":-1},game.sim,Vector3.ZERO,Vector3(2,1,2))
	var bounds:AABB=game.m8_buildings.model_bounds(model)
	var height:float=bounds.size.y
	var center:=Vector3.UP*height*.5
	var cam:=Camera3D.new()
	view.add_child(cam)
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.size=maxf(2.4,height*.9+1.6)*(1.26 if host!=null else .76)
	cam.position=center+Vector3(3,3.2,5)
	cam.look_at(center)
	var sun:=DirectionalLight3D.new()
	view.add_child(sun)
	sun.rotation_degrees=Vector3(-48,32,0)
	var env:=Environment.new()
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure=1.0
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("#e2ecff")
	env.ambient_light_energy=.88
	sun.light_energy=1.38
	cam.environment=env
	return view.get_texture()

func view_root(view:SubViewport)->Node3D:
	var pivot:=Node3D.new()
	view.add_child(pivot)
	return pivot

func military_report()->String:
	var lines:=PackedStringArray()
	var sim=game.sim
	if game.rival_controller.active:
		var rival=game.rival_controller
		for battle in rival.battles:
			var own:bool=battle.side==1
			if not rival.battle_host(battle).buildings.has(battle.target):continue
			var target:Dictionary=rival.battle_host(battle).buildings[battle.target]
			var phase:String="Anmarsch" if battle.state=="march" else "Schlacht"
			if own:
				lines.append("%s · %d Angreifer · %d Verteidiger"%[phase,battle.units.size(),rival.defenders(battle).size()])
			else:
				lines.append("%s · %d Angreifer · %d Verteidiger"%[sim.catalogue[target.type].name,battle.units.size(),rival.defenders(battle).size()])
		for i in range(rival.events.size()-1,-1,-1):
			var event:Dictionary=rival.events[i]
			if sim.simulation_ticks-int(event.get("tick",0))>300:break
			if event.type=="reclaim":
				lines.append("Posten zurückerobert" if event.side==1 else "Posten verloren")
				break
			if event.type not in ["capture","repelled"]:continue
			var won:bool=(event.side==1)==(event.type=="capture")
			lines.append(("Sieg" if won else "Niederlage")+" · "+("Posten erobert" if event.type=="capture" else "Angriff abgewehrt"))
			break
	else:
		for battle in sim.battles:
			lines.append("%s · %d Soldaten"%["Anmarsch" if battle.state=="march" else "Schlacht",battle.troops.size()])
		if not sim.battle_history.is_empty():
			lines.append("Posten erobert" if sim.battle_history.back().result=="capture" else "Angriff abgewehrt")
	return "\n".join(lines)

var view_choice:OptionButton
var navigation:HBoxContainer
var tags:Dictionary={}
var ledger_tags:Control

func cycle_building(direction:int):
	var s=game.sim
	if not s.buildings.has(game.inspect_building):return
	var current=s.buildings[game.inspect_building]
	var list:Array=[]
	for b in s.buildings.values():
		if b.type==current.type:list.append(b.id)
	var id=list[posmod(list.find(current.id)+direction,list.size())]
	var target=s.buildings[id].p
	game.focus=game.position_of(target)
	game.focus.y=0.
	game.zoom_anchor_active=false
	game.update_camera()
	game.click(target)
	refresh_details()

func update_labels():
	if view_choice.selected<2:
		ledger_tags.hide()
		return
	ledger_tags.show()
	var active:Dictionary={}
	var sim=game.sim
	for b in sim.buildings.values():
		var army:bool=sim.military.garrisons.has(b.type)
		if army!=(view_choice.selected==3):continue
		var point:Vector3=game.position_of(b.p)
		var screen:Vector2=game.camera.unproject_position(point)
		if not root.get_rect().has_point(screen):continue
		if not tags.has(b.id):
			var tag:=Label.new()
			tag.mouse_filter=Control.MOUSE_FILTER_IGNORE
			tag.add_theme_stylebox_override("normal",Ui.box(Color("#24160bdc"),Ui.GOLD,4.,5))
			tag.add_theme_font_size_override("font_size",12)
			ledger_tags.add_child(tag)
			tags[b.id]=tag
		var tag:Label=tags[b.id]
		var state:String=sim.phase_name(b)
		if b.done:
			state=("Besatzung %d"%b.get("garrison",[]).size()) if army else ("Pause" if b.get("paused",false) else ("Verbunden" if b.id==1 or not sim.route(sim.hq_flag,b.flag).is_empty() else "Weg fehlt"))
		tag.text=sim.catalogue[b.type].name+"  ·  "+state
		tag.reset_size()
		tag.position=screen-Vector2(tag.size.x*.5,42)
		active[b.id]=true
	for id in tags.keys():
		if not active.has(id):
			tags[id].queue_free()
			tags.erase(id)

const Orb=preload("res://medallion.gd")
var options:PanelContainer
var messages:PanelContainer
var actions:Dictionary={}
var portrait:TextureRect
var portrait_key:=""
var goods_grid:GridContainer
var hq_rows:Dictionary={}
var hq_page:=0
var hq_slots:Dictionary={}
var tabs:HBoxContainer
var show_army:=false
var speed:Button
var hint:Label

func popup(pos:Vector2)->PanelContainer:
	var panel:=PanelContainer.new()
	root.add_child(panel)
	panel.position=pos
	panel.add_theme_stylebox_override("panel",Ui.panel(11.))
	panel.hide()
	return panel

func column(panel:PanelContainer)->VBoxContainer:
	var col:=VBoxContainer.new()
	panel.add_child(col)
	return col

func close_popups()->bool:
	var was_open:bool=troops.visible or game.menu_m7.mission_panel.visible or options.visible or messages.visible or game.menu_m7.ledger.visible or is_instance_valid(gallery)
	troops.hide()
	game.menu_m7.mission_panel.hide()
	options.hide()
	messages.hide()
	game.menu_m7.ledger.hide()
	close_gallery()
	next_update=0.
	return was_open

func toggle_pop(panel:Control):
	var open:=not panel.visible
	close_popups()
	panel.visible=open

func orb(id:String,tip:String,point:Vector2,fn:Callable,diameter:=46.)->Button:
	var b:=Orb.new()
	b.icon_id=id
	b.name="Ring_"+id
	root.add_child(b)
	b.set_anchors_preset(Control.PRESET_BOTTOM_LEFT if point.x>0 else Control.PRESET_BOTTOM_RIGHT)
	b.offset_left=point.x-diameter*.5
	b.offset_top=point.y-diameter*.5
	b.offset_right=point.x+diameter*.5
	b.offset_bottom=point.y+diameter*.5
	b.tooltip_text=tip
	b.pressed.connect(fn)
	return b

func tool(key:String):
	close_popups()
	game.cancel_tool()
	actions[key].pressed.emit()
	if key=="Weg":game.status.text="Startfahne und Zielfahne anklicken"
	if key=="Flagge":game.status.text="Freien Platz oder Weg wählen"

func select_hq():
	close_popups()
	game.cancel_tool()
	game.click(game.sim.start)
	next_update=0.

func build_rings():
	var disk=orb("portrait","Haupthaus und Vorräte",Vector2(123,-120),select_hq,192.)
	disk.big=true
	portrait=TextureRect.new()
	disk.add_child(portrait)
	portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT,Control.PRESET_MODE_MINSIZE,12)
	portrait.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	portrait.mouse_filter=Control.MOUSE_FILTER_IGNORE
	disk.clip_contents=true
	orb("build","Gebäude bauen  ·  B",Vector2(191,-197),open_gallery,52.)
	orb("road","Weg bauen",Vector2(222,-143),func():tool("Weg"))
	orb("flag","Fahne setzen",Vector2(219,-89),func():tool("Flagge"))
	orb("attack","Angriff vorbereiten",Vector2(183,-44),func():tool("Angriff"))
	orb("prev","Vorheriges Gebäude derselben Art",Vector2(64,-39),cycle_building.bind(-1),38.)
	orb("next","Nächstes Gebäude derselben Art",Vector2(119,-24),cycle_building.bind(1),38.)
	orb("goods","Waren und Transportprioritäten",Vector2(-226,-218),func():toggle_pop(game.menu_m7.ledger);game.menu_m7.refresh_ledger())
	orb("view","Kartenansicht wählen",Vector2(-257,-151),cycle_view)
	orb("home","Zum Haupthaus",Vector2(-251,-87),func():select_hq();game.focus=game.position_of(game.sim.start);game.focus.y=0.;game.zoom_anchor_active=false;game.update_camera())
	speed=orb("speed","Tempo wechseln",Vector2(-205,-31),func():game.current_speed=fmod(game.current_speed+1.,4.))
	move(view_choice,options.get_child(0))
	attack_row=HBoxContainer.new()
	detail_panel.get_child(0).add_child(attack_row)
	sources=OptionButton.new()
	sources.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	attack_row.add_child(sources)
	move(dispatch_choice,attack_row)
	strike=make_button(attack_row,"Angreifen",send_attack)
	attack_row.hide()
	move(split_toggle,navigation.get_parent())
	dispatch_choice.hide()
	split_toggle.hide()
	hint=text(root,"",14)
	hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hint.offset_left=-290;hint.offset_right=290;hint.offset_top=-225;hint.offset_bottom=-191
	hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_stylebox_override("normal",Ui.panel(5.))
	hint.hide()
	walk_button=make_button(root,"Dorfrundgang · F",func():game.toggle_walk_mode())
	walk_button.name="WalkModeButton"
	walk_button.set_anchors_preset(Control.PRESET_TOP_LEFT)
	walk_button.offset_left=220;walk_button.offset_top=10;walk_button.offset_right=378;walk_button.offset_bottom=42
	walk_button.tooltip_text="Zwischen Übersicht und Dorfrundgang wechseln (F)"
	walk_hint=text(root,"",13)
	walk_hint.name="WalkModeHint"
	walk_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	walk_hint.offset_left=-360;walk_hint.offset_right=360;walk_hint.offset_top=-76;walk_hint.offset_bottom=-14
	walk_hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	walk_hint.add_theme_stylebox_override("normal",Ui.panel(6.))
	walk_hint.hide()
	var col:=detail_panel.get_child(0)
	tabs=HBoxContainer.new()
	col.add_child(tabs)
	col.move_child(tabs,2)
	make_button(tabs,"Waren",func():show_army=false;hq_page=0;next_update=0.)
	make_button(tabs,"Handwerk",func():show_army=false;hq_page=1;next_update=0.)
	make_button(tabs,"Werkzeuge",func():show_army=false;hq_page=2;next_update=0.)
	make_button(tabs,"Soldaten",func():show_army=true;next_update=0.)
	make_button(tabs,"Transport",func():toggle_pop(game.menu_m7.ledger);game.menu_m7.refresh_ledger())
	goods_grid=GridContainer.new()
	goods_grid.columns=10
	col.add_child(goods_grid)
	col.move_child(goods_grid,3)
	var pages=[
		["wood","boards","stone","clay","brick","granite","coal","iron","bars","gold","grain","flour","bread","water","fish","meat","milk","cheese","beer","coins"],
		["wool","sheep","ox","pig_live","hide","leather","cloth","kilt","whisky","preserved","salt","gemstone","pretzel","weapons","shield","armor","lumber"],
		["hammer","axe","hoe","pickaxe","spade","saw","tongs","net","bow","bucket","horn","knife","milltool","needle","oven_tool","tools"]]
	for key in pages[0]+pages[1]+pages[2]:
		var slot:=PanelContainer.new()
		goods_grid.add_child(slot)
		slot.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		slot.tooltip_text=GOODS.get(key,preload("res://tool_art.gd").LABELS.get(key,key))
		slot.add_theme_stylebox_override("panel",Ui.box(Color("#180f0b"),Color("#75522f"),2.,3))
		var content:=column(slot)
		content.mouse_filter=Control.MOUSE_FILTER_IGNORE
		content.add_theme_constant_override("separation",0)
		var glyph:=Glyph.new()
		glyph.resource=key
		glyph.tone=Color(CORE_COLORS.get(key,"#eab15d"))
		content.add_child(glyph)
		var amount:=text(content,"0",13)
		amount.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		amount.add_theme_color_override("font_color",Ui.GOLD)
		amount.mouse_filter=Control.MOUSE_FILTER_IGNORE
		hq_rows[key]=amount
		hq_slots[key]=[slot,0 if key in pages[0] else 1 if key in pages[1] else 2]
		glyph.custom_minimum_size=Vector2(30,27)
	for pop in [messages,options]:root.move_child(pop,-1)

func refresh_ring():
	var s=game.sim
	var inspect:bool=game.selection=="inspect" and s.buildings.has(game.inspect_building)
	var id:String=s.buildings[game.inspect_building].type if inspect else (game.selection if s.catalogue.has(game.selection) and s.catalogue[game.selection].enabled else "hq")
	var key:String=s.culture+"/"+id
	if portrait_key!=key:
		portrait_key=key
		for child in portrait.get_children():child.queue_free()
		portrait.texture=portrait_texture(id,portrait)
	highlight(game.inspect_building if inspect else -1)
	var hq:bool=inspect and id=="hq"
	var local_post=s.buildings.get(game.inspect_building,{})
	troops_button.visible=inspect and local_post.done and not local_post.has("fire") and not local_post.get("captured",false) and (hq or id=="barracks" or s.military.garrisons.has(id))
	if troops.visible:
		if not troops_button.visible or troops.site_id!=game.inspect_building or game.menu_m7.is_open():troops.hide()
		else:
			troops.refresh(s,local_post)
			detail_panel.hide()
	tabs.visible=hq
	goods_grid.visible=hq and not show_army
	var rescue:bool=game.rescue_target>0 and game.rival_controller.active and game.selection=="inspect"
	if rescue and not game.rival_controller.ai.buildings.get(game.rescue_target,{}).has("fire"):
		game.cancel_tool()
		rescue=false
	tear.visible=not rescue
	save_fire.visible=rescue
	card.visible=(inspect and not hq) or rescue
	orders.visible=card.visible
	game.info.get_parent().visible=not goods_grid.visible and not card.visible
	roster.hide()
	detail_panel.offset_top=(-268 if id=="barracks" or s.mine_ore(id)!="" or s.military.garrisons.has(id) else -225) if card.visible else -185
	hint.offset_top=detail_panel.offset_top-40
	hint.offset_bottom=detail_panel.offset_top-6
	if hq:
		detail_head.text="HAUPTQUARTIER  ·  HAUPTHAUS"
		for res in hq_rows:
			hq_rows[res].text=str(s.stock.get(res,0))
			hq_slots[res][0].visible=hq_slots[res][1]==hq_page
			hq_slots[res][0].modulate.a=1. if s.stock.get(res,0)>0 else .55
		for i in 4:
			tabs.get_child(i).add_theme_color_override("font_color",Ui.GOLD if i==(3 if show_army else hq_page) else Color("#d2b798"))
		if show_army:
			var guards:=0
			var stationed:=0
			for b in s.buildings.values():
				guards+=b.get("garrison",[]).size()
				stationed+=b.get("stationed",[]).size()
			game.info.text="Reserve im Haupthaus   %d\nIn Kasernen   %d\nSoldaten in Wachgebäuden   %d\nMünzen   %d"%[s.stock.get("soldier",0),stationed,s.stock.get("coins",0)]
		else:game.info.text="Vorrat: "+formatted_goods(s.stock)
	rotate_button.visible=s.catalogue.has(game.selection)
	hint.visible=game.selection!="inspect" and detail_panel.visible
	hint.text=game.status.text
	if rescue:
		var old=game.rival_controller.ai
		var burning:Dictionary=old.buildings[game.rescue_target]
		var cost:Dictionary=s.rescue_cost(burning)
		detail_head.text=String(old.catalogue[burning.type].name).to_upper()+"   ·   Brand"
		field(0,"RESTZEIT","%d Sekunden"%ceili(burning.fire))
		field(1,"RETTUNG",formatted_goods(cost) if not cost.is_empty() else "Nicht möglich")
		field(2,"VORRAT","Holz %d · Stein %d"%[s.stock.get("wood",0),s.stock.get("stone",0)])
		gauge.show()
		gauge.value=100.*burning.fire/s.military.fire_seconds
		save_fire.disabled=cost.is_empty() or cost.keys().any(func(k):return s.stock.get(k,0)<cost[k])
		if cost.is_empty():save_fire.text="Kein passender Bauplan" if burning.done else "Baustelle brennt ab"
		else:save_fire.text="Material fehlt" if save_fire.disabled else "Löschen und übernehmen"
	elif inspect and not hq:
		var site:Dictionary=s.buildings[game.inspect_building]
		if site.has("fire"):
			detail_head.text=String(s.catalogue[id].name).to_upper()+"   ·   Verloren"
			field(0,"BRAND","%d Sekunden"%ceili(site.fire))
			field(1,"BETRIEB","Eingestellt")
			field(2,"GEBIET","Erobert")
			orders.hide()
			gauge.hide()
			return
		site_card(s,site,s.catalogue[id],not route_button.visible)
		if s.military.garrisons.has(id):
			hint.text="Palisade · +35 % Verteidigung" if site.get("fortified",false) else ("Palisade in Bau" if site.get("fortifying",false) else "G · Palisade für %d × %s"%[s.industry.palisade,GOODS[s.industry.timber[s.culture]]])
		elif not s.catalogue[id].output.is_empty():
			hint.text="G · Lagerziel %s     P · Pause     X · Abriss"%[str(site.goal) if site.get("goal",0)>0 else "∞"]
			if s.at_goal(site,s.catalogue[id]):hint.text+="   ·   Ziel erreicht"
		else:hint.text="X · Abriss"
		var message=site_feedback(s,site,s.catalogue[id],not route_button.visible)
		if message!="":hint.text=message
		hint.visible=message!="" or site.get("fortifying",false)
		detail_head.tooltip_text=hint.text
	elif game.inspect_road>=0 or s.flags.has(game.inspect_flag):
		hint.text="X · Entfernen"
		hint.show()
	if detail_panel.visible and (card.visible or hq):
		detail_panel.offset_top=-10-maxf(160.,detail_panel.get_combined_minimum_size().y)
		hint.offset_top=detail_panel.offset_top-40
		hint.offset_bottom=detail_panel.offset_top-6
	if Time.get_ticks_msec()<game.notice_end:
		hint.text=game.action_notice
		hint.show()
	speed.tooltip_text="Tempo ändern  ·  "+str(int(game.current_speed))+"×"

var rotate_button:Button
var glow:MeshInstance3D
var glow_id:=""
func highlight(id:int):
	if id<0:
		if is_instance_valid(glow):glow.hide()
		return
	var s=game.sim
	var key:="%s/%s/%s"%[game.world.get_instance_id(),id,s.terrain_epoch]
	if is_instance_valid(glow) and glow_id==key:
		glow.show()
		return
	if is_instance_valid(glow):glow.queue_free()
	glow_id=key
	var b:Dictionary=s.buildings[id]
	var cells:Array=s.building_cells(b)
	var center:=Vector3.ZERO
	for cell in cells:center+=game.position_of(cell)
	center/=cells.size()
	var radius:=maxf(.61,maxf(b.size.x,b.size.y)*.57)
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(72):
		for band in range(2):
			for k in [0,1,2,2,1,3]:
				var angle:float=(i+(k%2))*TAU/72.
				var edge:int=band+(1 if k>=2 else 0)
				var d:=radius+float(edge-1)*.066
				var p:=center+Vector3(cos(angle)*d,0,sin(angle)*d)
				p.y=game.landscape.sample(p.x,p.z)+.079
				st.set_color(Color(.44,.96,.53,.76 if edge==1 else 0.))
				st.add_vertex(p)
	var m:=StandardMaterial3D.new()
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo=true
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	glow=MeshInstance3D.new()
	glow.mesh=st.commit()
	glow.material_override=m
	glow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	game.world.add_child(glow)

func cycle_view():
	var i:=(view_choice.selected+1)%view_choice.item_count
	view_choice.select(i)
	view_choice.item_selected.emit(i)
	root.get_node("Ring_view").tooltip_text=view_choice.get_item_text(i)+" · Weiter zur nächsten Ansicht"

func deposit(p:Vector2i)->String:
	var tile=game.sim.tiles.get(p,{})
	if not tile.get("seen",false) or not tile.known or tile.ore=="":return ""
	return "%s   ·   %d Einheiten übrig"%[GOODS.get(tile.ore,tile.ore),tile.reserve]

func refresh_attack():
	attack_row.hide()
	if game.selection!="inspect" or game.attack_cell.x<0:return
	var target=game.attack_target(game.attack_cell)
	if target.is_empty():
		game.cancel_tool()
		return
	var entries:Array=[]
	for b in game.sim.buildings.values():
		if b.get("occupied",false) and not b.get("garrison",[]).is_empty() and not b.has("fire"):
			entries.append([b.id,"%s #%d · %d Soldaten"%[game.sim.catalogue[b.type].name,b.id,b.garrison.size()]])
	if entries!=source_list:
		var old=sources.get_selected_id()
		sources.clear()
		source_list=entries
		for item in entries:sources.add_item(item[1],item[0])
		if old>=0 and sources.get_item_index(old)>=0:sources.select(sources.get_item_index(old))
	attack_row.show()
	detail_head.text=target.title.to_upper()+"   ·   Feindliche Besatzung"
	strike.text="Zurückerobern" if target.reclaim else "Angreifen"
	strike.disabled=entries.is_empty()
	game.info.text="%d Verteidiger   ·   "%target.guards+("Keine Truppen verfügbar" if entries.is_empty() else "Wachgebäude und Truppenstärke wählen")

func send_attack():
	var target=game.attack_target(game.attack_cell)
	if target.is_empty() or game.selection!="inspect":return
	var source=sources.get_selected_id()
	var s=game.sim
	if not s.buildings.has(source):return
	var result:String
	if target.id==-1:
		result=s.attack(source,game.attack_cell,game.troop_limit if game.troop_limit>0 else s.buildings[source].garrison.size())
	else:result=game.rival_controller.launch(1,source,target.id,game.troop_limit,target.reclaim)
	if result=="":
		game.cancel_tool()
		attack_row.hide()
		game.status.text="Truppen rücken aus"
	else:
		game.status.text=result
		hint.text=result
		hint.show()
	next_update=0.

func selected_post()->Dictionary:
	var s=game.sim
	if game.selection!="inspect":return {}
	var b=s.buildings.get(game.inspect_building,{})
	if b.get("done",false) and s.military.garrisons.has(b.type) and not b.get("captured",false) and not b.has("fire"):return b
	var held=s.enemy_posts.get(game.held_cell,{})
	return held if game.held_cell.x>=0 and held.get("owner",0)==1 else {}

func guard_status(b,connected:bool)->String:
	if b.has("march_path"):return "Zum Haupthaus" if b.march_home else "Zum Posten"
	var diff=game.sim.guard_goal(b)-b.get("garrison",[]).size()
	if diff==0:return "Keine unterwegs"
	if not connected:return "Weg fehlt"
	if diff<0:return "Abzug geplant"
	return "Wartet auf Reserve" if game.sim.stock.get("soldier",0)==0 else "Verstärkung bestellt"

func change_guards(delta:int):
	var post=selected_post()
	if post.is_empty():return
	var s=game.sim
	var goal=s.guard_goal(post)
	if delta<0 and not post.has("guard_goal") and post.garrison.size()>0:goal=post.garrison.size()
	s.set_guard_goal(post,goal+delta)
	update(1.)

func refresh_guards():
	var post=selected_post()
	guard_row.visible=not post.is_empty()
	if post.is_empty():return
	var s=game.sim
	var goal=s.guard_goal(post)
	var limit=s.guard_limit(post)
	var held=post.has("owner")
	withdraw.disabled=goal<=(1 if held else 0)
	withdraw.tooltip_text="Ein Soldat sichert den eroberten Posten." if held else "Ohne Besatzung entfällt der Gebietsschutz."
	reinforce.disabled=goal>=limit
	strength.text="Ziel   %d / %d     ·     Reserve im HQ   %d"%[goal,limit,s.stock.get("soldier",0)]
	if held:
		detail_head.text="EROBERTER POSTEN"
		game.info.text="Vor Ort   %d     ·     "%post.garrison.size()+guard_status(post,true)

func site_feedback(s,b,d,connected:bool)->String:
	if b.get("captured",false):return ""
	if not connected:return "Fahne mit dem Haupthaus verbinden"
	if not b.done:
		if not s.crew.has(b.id) and s.stock.get(s.construction.builder_tool,0)<s.construction.tool_count:
			return "Alle Bautrupps beschäftigt oder kein Hammer verfügbar"
		var shortage={}
		for key in d.cost:
			var missing=int(d.cost[key])-int(b.get("build_spent",{}).get(key,0))-int(b.stock.get(key,0))-int(b.requested.get(key,0))
			if missing>0:shortage[key]=missing
		if not shortage.is_empty():return "Baumaterial fehlt   ·   "+formatted_goods(shortage)
		return ""
	if b.get("paused",false) or b.has("staff_path") or b.has("job") or b.get("working",false) or s.at_goal(b,d):return ""
	if s.mine_ore(b.type)!="" and s.tiles[b.p].reserve<=0:return "Vorkommen erschöpft   ·   Neuen Standort erkunden"
	if not b.pending.is_empty():return "Abholung ausstehend   ·   "+formatted_goods(b.pending)
	if d.get("profession","")!="" and not b.get("profession_tool",false):
		if s.professions.size()>=int(s.industry.labor_capacity)+int(preload("res://realms.gd").state(s).people):return "Keine freie Fachkraft"
		if s.stock.get(d.tool,0)==0 and b.stock.get(d.tool,0)==0 and b.requested.get(d.tool,0)==0:
			return "Werkzeug fehlt   ·   "+str(GOODS.get(d.tool,preload("res://tool_art.gd").LABELS.get(d.tool,d.tool)))
	if b.type in ["wood","quarry"] and s.job_candidate(b).is_empty():
		return "Kein erreichbarer Baum   ·   Förster in der Nähe bauen" if b.type=="wood" else "Kein erreichbarer Stein   ·   Standort und Wege prüfen"
	if not d.input.is_empty():
		var missing={}
		for key in d.input:
			var n=int(d.input[key])
			for item in (s.industry.food_preference if key=="food" else [key]):
				n-=int(b.stock.get(item,0))+int(b.requested.get(item,0))
			if n>0:missing[key]=n
		if not missing.is_empty():return "Für den nächsten Durchgang fehlt   ·   "+formatted_goods(missing)
	return ""
