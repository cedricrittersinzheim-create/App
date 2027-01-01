extends CanvasLayer
const R=preload("res://realms.gd")
const Hex=preload("res://hex_grid.gd")
const Ui=preload("res://ui_theme_m8.gd")
var g
var panel:PanelContainer
var banner:Button
var content:VBoxContainer
var message:Label
var status:Label
var boat:Node3D
var moored:Array=[]
var dock_key:=""
var last_world:=0
var page:=0
var refresh:=0.
var saved_tick:=0
var narration:=""
var selected_slot:=""
const TABS=["Reich","Seefahrt","Diplomatie","Spielstände","Spielhilfe"]
func setup(game):
	g=game
	layer=11
	banner=Button.new()
	banner.theme=Ui.create()
	banner.text="REICHSRAT   ·   F2"
	add_child(banner)
	banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	banner.offset_left=-112
	banner.offset_right=112
	banner.offset_top=4
	banner.offset_bottom=36
	banner.pressed.connect(toggle)
	panel=PanelContainer.new()
	panel.theme=Ui.create()
	panel.add_theme_stylebox_override("panel",Ui.panel(16))
	add_child(panel)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left=-370
	panel.offset_top=-212
	panel.offset_right=370
	panel.offset_bottom=212
	var column:=VBoxContainer.new()
	panel.add_child(column)
	var row:=HBoxContainer.new()
	column.add_child(row)
	for i in TABS.size():button(row,TABS[i],show_page.bind(i))
	button(row,"Schließen",toggle)
	status=g.hud_m8.text(column,"",15)
	status.add_theme_color_override("font_color",Color("#ffce78"))
	g.hud_m8.separator(column)
	content=VBoxContainer.new()
	content.size_flags_vertical=Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation",10)
	column.add_child(content)
	message=g.hud_m8.text(column,"",14,true)
	panel.hide()
func button(row,title,cb):
	var b:=Button.new()
	b.text=title
	b.custom_minimum_size.y=32
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	row.add_child(b)
	b.pressed.connect(cb)
	return b
func toggle():
	if panel.visible:panel.hide()
	else:
		g.hud_m8.close_popups()
		show_page(page)
func _input(e):
	if not visible or g.menu_m7.is_open():return
	if e is InputEventKey and e.pressed and not e.echo and (e.keycode==KEY_F2 or (panel.visible and e.keycode==KEY_ESCAPE)):
		toggle()
		get_viewport().set_input_as_handled()
func line(t):
	g.hud_m8.text(content,t,16,true)
	narration+=t+" "
func buttons(items):
	var row:=HBoxContainer.new()
	content.add_child(row)
	for key in items:button(row,items[key],act.bind(key))
func act(key):
	if key=="stall":
		locate_stall()
		return
	if g.menu_m7.front.network.duel_mode and key in ["peace","trade","island"]:
		message.text="Im LAN-Duell entscheidet jedes Reich selbst."
		return
	message.text=g.rival_controller.invite_island() if key=="island" else R.command(g.sim,key)
func show_page(index):
	page=index
	panel.show()
	message.text=""
	narration=""
	selected_slot=""
	for child in content.get_children():
		content.remove_child(child)
		child.queue_free()
	var s=g.sim
	var r=R.state(s)
	match index:
		0:
			line("Je Wohnhaus entstehen %d Plätze. Lager halten je %d Bretter und Steine bereit. Beide brauchen einen Weg zum Haupthaus."%[s.industry.residents_per_home,s.industry.depot_target])
			line("Eine Kulturstätte segnet die Produktion für zwei Minuten. Das Flussreich fördert Äcker, Brunnen und Lehm, das Hochland die Metallverarbeitung und der Alpenbund Mühlen, Bäckereien und Sägewerke.")
			line("In Wachgebäuden erhöhen Münzen den Rang der Besatzung. Mit G bestellst du eine Palisade für den gewählten Posten.")
			var offers={}
			for action in s.industry.offerings:
				var entry=s.industry.offerings[action]
				if entry.get("culture",s.culture)==s.culture:
					offers[action]="Segen · %d × %s"%[entry.amount,entry.label]
			buttons(offers)
			buttons({"train":"Beförderungen umschalten","stall":"Stau zeigen","monument":"Weltwunder-Stufe bauen (%d/4)"%[int(r.get("monument_stage",0))]})
		1:
			var cfg=g.sim.industry
			var timber="Holz" if cfg.timber[g.sim.culture]=="wood" else "Bretter"
			line("Werft und Hafen am Wasser mit dem Haupthaus verbinden. Ein Schiff kostet %d × %s und %d Eisen. Bauzeit nach Anlieferung %d Sekunden."%[cfg.ship_timber,timber,cfg.ship_iron,cfg.ship_seconds])
			line("Fracht zwischen zwei erreichbaren Häfen transportiert %d × %s. Eine Expedition gründet für %d × %s einen Außenposten an einer freien Küste."%[cfg.freight,timber,cfg.expedition,timber])
			line("Der Segler bleibt als Fähre an der neuen Fahne. Verbinde dort weitere Gebäude. Die Flotte kann eine Fahrt gleichzeitig unternehmen.")
			buttons({"ship":"Segler bauen","freight":"Fracht senden","explore":"Expedition"})
		2:
			line("Im KI-Gefecht kannst du alle 60 Sekunden Korn gegen Stein tauschen. Eine Waffenruhe stoppt neue Angriffe beider Seiten für drei Minuten. Begonnene Kämpfe laufen weiter.")
			line("Drei eroberte Posten entscheiden das Gefecht. Nach 45 Spielminuten zählen Eroberungen doppelt und besetzte Militärgebäude einfach. Gleichstand ergibt ein Unentschieden.")
			line("Lade die dritte Kultur als eigenständige Inselwirtschaft ein. Ein zweiter Klick schließt für vier Korn ein fünfminütiges Bündnis. Bei Überschuss liefert die Insel alle 30 Sekunden ein Brett.")
			buttons({"island":"Inselbund","peace":"Waffenruhe · %d Münzen"%[int(s.industry.peace_coins)*(1+int(r.get("peace_count",0)))],"trade":"%d Korn -> %d Stein"%[s.industry.trade_grain,s.industry.trade_stone],"trade_iron":"4 Bauholz -> 2 Eisen","trade_coal":"4 Korn -> 2 Kohle","trade_granite":"2 Münzen -> 3 Granit"})
		3:
			line("Die automatische Sicherung erfolgt alle fünf Spielminuten. Laden ersetzt die laufende Partie. Zum Bestätigen zweimal dieselbe Schaltfläche drücken.")
			for i in range(4):
				var row:=HBoxContainer.new()
				content.add_child(row)
				var path="user://slot%d.save"%i
				var caption="Automatisch" if i==0 else "Spielstand %d"%i
				var stamp="Leer"
				if FileAccess.file_exists(path):stamp=Time.get_datetime_string_from_unix_time(FileAccess.get_modified_time(path),true)+" UTC"
				g.hud_m8.text(row,caption+"   ·   "+stamp,14).custom_minimum_size.x=420
				if i>0:button(row,"Speichern",slot.bind(path,true))
				button(row,"Laden",slot.bind(path,false))
		4:
			line("1   B öffnet die Baupläne. Wähle einen Holzfäller nahe am Wald. T dreht den Plan. Klicke auf freies Land in deinem Gebiet.")
			line("2   Wähle das Wegsymbol unten links. Klicke die Fahne des Haupthauses und die neue Fahne an. Träger bringen Baumaterial. Orange bedeutet fehlender Anschluss, Rot bedeutet volle Fahne.")
			line("3   Ergänze Sägewerk und Steinbruch. Im Flussreich nutzt du Lehm und Ziegel. Ein besetzter Wachturm verschiebt die Grenze.")
			line("WASD verschiebt die Karte, Q und E drehen sie. P pausiert einen Betrieb. G setzt ein Lagerziel. Zweimal X reißt ab. M öffnet das Hauptmenü.")
	if index==4:button(content,"Geführten Start auf dieser Karte beginnen",begin_lesson)
	if index!=3:
		var row:=HBoxContainer.new()
		content.add_child(row)
		button(row,"Vorlesen",speak)
		button(row,"Stopp",func():DisplayServer.tts_stop())
	update_info()
func speak():
	var voices:=DisplayServer.tts_get_voices_for_language("de")
	if voices.is_empty():
		message.text="Keine deutsche Systemstimme verfügbar."
		return
	DisplayServer.tts_speak(narration,voices[0],65,1.,1.,0,true)
func slot(path,write):
	if g.menu_m7.front.network.peer:
		message.text="Bitte zuerst die LAN-Sitzung beenden."
		return
	if not write and not FileAccess.file_exists(path):
		message.text="Dieser Platz ist leer."
		return
	var key=path+str(write)
	if (not write or FileAccess.file_exists(path)) and selected_slot!=key:
		selected_slot=key
		message.text="Zum Bestätigen nochmals drücken."
		return
	selected_slot=""
	if write:
		var ok=save_safe(path)
		show_page(3)
		message.text="Gesichert" if ok else "Speichern fehlgeschlagen"
	else:
		var before=g.sim
		g.load_saved_world(path)
		if g.sim!=before:panel.hide()
		else:message.text="Laden fehlgeschlagen"
func save_safe(path)->bool:
	var tmp=path+".tmp"
	if not g.save_current_world(tmp):return false
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp),ProjectSettings.globalize_path(path))!=OK:return false
	thumbnail(path)
	return true
func update_info():
	var s=g.sim
	var r=R.state(s)
	status.text="Fachkräfte %d/%d   ·   Segler %d   ·   Segen %d s   ·   Beförderung %s"%[s.professions.size(),int(s.industry.labor_capacity)+r.people,r.ships,maxi(0,r.blessing-s.simulation_ticks)/10,"an" if r.training else "aus"]
	if page==1:status.text="Werften %d   ·   Häfen %d   ·   Segler %d   ·   Außenposten %d   ·   %s"%[R.sites(s,"shipyard").size(),R.sites(s,"port").size(),r.ships,r.settlements.size(),"Im Hafen" if r.voyage.is_empty() else "Auf See"]
	if page==2:status.text="Waffenruhe %d s   ·   %s"%[maxi(0,r.peace-s.simulation_ticks)/10,r.result if r.result!="" else "Diplomatie"]
	if page==2 and r.result!="" and r.has("final_points"):
		status.text="%s   ·   Eigene Punkte %d   ·   Gegner %d"%[r.result,r.final_points[0],r.final_points[1]]
	if page==2 and g.rival_controller.island!=null and r.result=="":
		var island=g.rival_controller.island
		status.text+="   ·   Insel %d Bauten   ·   Bund %d s"%[island.buildings.size(),maxi(0,g.rival_controller.island_until-s.simulation_ticks)/10]
func fleet(s,r):
	if r.voyage.is_empty():
		if is_instance_valid(boat):boat.queue_free();boat=null
		return
	if not is_instance_valid(boat):boat=make_ship()
	var v=r.voyage
	var a=Hex.world(v.path[v.index])
	var b=Hex.world(v.path[mini(v.path.size()-1,v.index+1)])
	var pos=a.lerp(b,(s.simulation_ticks%10+g.accumulator*10.)*.1)
	boat.position=Vector3(pos.x,.07+.025*sin(g.weather.elapsed*2.),pos.y)
	boat.rotation.y=atan2(b.x-a.x,b.y-a.y)
func _process(dt):
	visible=not g.menu_m7.is_open()
	if not visible:return
	var s=g.sim
	if s.buildings.is_empty():return
	if last_world!=g.world.get_instance_id():
		last_world=g.world.get_instance_id()
		stalls.clear()
		saved_tick=s.simulation_ticks
		panel.hide()
	var r=R.state(s)
	fleet(s,r)
	refresh-=dt
	if refresh>0:return
	refresh=.35
	check_transport(s)
	update_lesson()
	harbor_view(s,r)
	if panel.visible:update_info()
	if r.message!="":
		g.status.text=r.message
		message.text=r.message
		r.message=""
	if s.simulation_ticks-saved_tick>=int(s.industry.autosave_ticks):
		saved_tick=s.simulation_ticks
		if save_safe("user://slot0.save"):g.status.text="Automatisch gespeichert"
		else:g.status.text="Automatisches Speichern fehlgeschlagen"
	if r.result!="" and not r.get("ack",false):
		g.current_speed=0.
		show_page(2)
		r.ack=true
		message.text="Gefechtsende. Zum Weiterspielen das Tempo wieder erhöhen."

var lesson:PanelContainer
var instruction:Label
var lesson_start:=0
func begin_lesson():
	panel.hide()
	if is_instance_valid(lesson):lesson.queue_free()
	lesson=PanelContainer.new()
	lesson.theme=Ui.create()
	lesson.add_theme_stylebox_override("panel",Ui.panel(10))
	add_child(lesson)
	lesson.set_anchors_preset(Control.PRESET_CENTER_TOP)
	lesson.offset_left=-284
	lesson.offset_right=284
	lesson.offset_top=51
	lesson.offset_bottom=118
	var row:=HBoxContainer.new()
	lesson.add_child(row)
	instruction=g.hud_m8.text(row,"",15,true)
	instruction.custom_minimum_size.x=442
	button(row,"Beenden",func():lesson.queue_free())
	lesson_start=g.world.get_instance_id()
	update_lesson()
func update_lesson():
	if not is_instance_valid(lesson):return
	var s=g.sim
	if lesson_start!=g.world.get_instance_id():lesson.queue_free();return
	var connected:=false
	var planned:=false
	var built:=false
	for b in s.buildings.values():
		if b.type!="wood":continue
		planned=true
		if not s.route(s.hq_flag,b.flag).is_empty():
			connected=true
			if b.done:built=true
	if built:
		instruction.text="4 / 4   Der Holzfäller ist angeschlossen. Als Nächstes versorgt er dein Sägewerk mit Holz." if s.culture!="river" else "4 / 4   Der Holzfäller ist angeschlossen. Baue als Nächstes eine Lehmgrube nahe am Wasser."
	elif connected:instruction.text="3 / 4   Verfolge die Lieferungen an der Fahne. Die Baustelle wird fertig, sobald Material und Bautrupp eintreffen."
	elif planned:instruction.text="3 / 4   Wähle unten links das Wegsymbol. Klicke die Fahne des Haupthauses und die orange Baustellenfahne an."
	elif g.selection=="wood":instruction.text="2 / 4   Klicke auf eine freie Stelle nahe am Wald. T dreht das Haus. Der Eingang braucht Platz für die Fahne."
	elif is_instance_valid(g.hud_m8.gallery):instruction.text="1 / 4   Wähle im Reiter Klein den Holzfäller."
	else:instruction.text="1 / 4   Drücke B für den Baukatalog. Wir bauen gemeinsam einen Holzfäller."


func make_ship()->Node3D:
	var vessel=Node3D.new()
	g.world.add_child(vessel)
	for i in 4:g.box(vessel,Vector3(0,.045*i,0),Vector3(.26+i*.05,.05,.68+i*.1),Color("#70432d"))
	g.box(vessel,Vector3(0,.49,0),Vector3(.045,.76,.045),Color("#462814"))
	for i in 9:g.box(vessel,Vector3(0,.34+i*.056,.08*sin(i*PI/8.)),Vector3(.54-i*.034,.06,.025),Color("#ecd6ae") if i!=6 else Color("#ac452f"))
	return vessel

func harbor_view(s,r):
	var key=str([g.world.get_instance_id(),r.ships,s.revision])
	if key==dock_key:return
	dock_key=key
	var ports=R.sites(s,"port")
	var n=0 if ports.is_empty() else mini(ports.size(),r.ships)
	if not moored.is_empty() and not is_instance_valid(moored.front()):moored.clear()
	while moored.size()>n:moored.pop_back().queue_free()
	for i in n:
		if i>=moored.size():moored.append(make_ship())
		var cell=R.harbor(s,s.building_cells(ports[i]))
		var center=Hex.world(cell)
		moored[i].position=Vector3(center.x,.055,center.y)
		moored[i].rotation.y=-ports[i].rot*PI/3.+.26

var stalls:Dictionary={}
var bottleneck:=Vector2i(-1,-1)
func check_transport(s):
	var current:Dictionary={}
	var previous:=bottleneck
	bottleneck=Vector2i(-1,-1)
	var longest:=0
	for road in s.roads:
		if road.state not in ["waiting_departure","waiting_arrival"]:continue
		var point:Vector2i=road.b if (road.dir>0)==(road.state=="waiting_arrival") else road.a
		var key:=str([road.a,road.b,road.state,road.dir,road.wait_reason])
		current[key]=stalls.get(key,s.simulation_ticks)
		var age:int=s.simulation_ticks-current[key]
		if age>=int(s.industry.stall_ticks) and age>longest:
			longest=age
			bottleneck=point
	stalls=current
	if previous!=bottleneck:
		banner.text="REICHSRAT   ·   F2" if longest==0 else "TRANSPORTSTAU   ·   F2"
		if longest:g.status.text="Transport seit 30 Sekunden blockiert. Reichsrat → Reich → Stau zeigen."

func locate_stall():
	if not g.sim.flags.has(bottleneck):
		message.text="Kein anhaltender Transportstau."
		return
	g.stop_pan()
	g.focus=g.position_of(bottleneck)
	g.focus.y=0.
	g.inspect_flag=bottleneck
	g.target_zoom=minf(g.target_zoom,16.)
	g.inspect_logistics()
	panel.hide()

func thumbnail(path:String):
	var sidecar:=path+".png"
	if FileAccess.file_exists(sidecar):DirAccess.remove_absolute(ProjectSettings.globalize_path(sidecar))
	if DisplayServer.get_name()=="headless":return
	var img:=get_viewport().get_texture().get_image()
	if img==null or img.is_empty():return
	img.resize(224,140,Image.INTERPOLATE_LANCZOS)
	img.save_png(sidecar)
