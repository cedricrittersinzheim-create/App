extends Node
const View=preload("res://guest_world.gd")
var guest
var screen:PanelContainer
var last_world:=""
var next_people:=0
var scene_button:Button
var normal_controls:VBoxContainer
var pick:Button
var kind:OptionButton
var overview:Label
var selected_site:=false
var map_tool:OptionButton
var first_flag:=-1
var demolition:=-1
const ORDERS=["ship","explore","freight","bless","train"]
var local_stats:Label
var partner_controls:VBoxContainer
const PORT=28426
const GOODS=["boards","stone","wood","fish","tools","soldier"]
const NAMES=["Bretter","Stein","Holz","Fisch","Werkzeug","Soldaten"]
var BUILD:Array=["wood","farm","well","quarry"]
var catalogues:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://catalogue.json"))
var duel_mode:=false
var remote_culture:=""
var sources:OptionButton
var targets:OptionButton
var army:HBoxContainer
var troop_count:OptionButton
var previous_orders:=""
var event_cursor:=0
var takeover:Button
var menu
var peer:ENetMultiplayerPeer
var host:=false
var partner:=0
var pin:=""
var message:Label
var status:="Nicht verbunden"
var stats:Label
var snapshot:=""
var controls:VBoxContainer
var play:Button
var next_send:=0
var cooldown:=0
var pending_cmds:Array=[]
var last_map_send:=0
var last_struct_key:=""
var result:=""
var deadline:=0
var pending:=0

func setup(m):
	menu=m
	screen=PanelContainer.new()
	menu.menu_root.add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.add_theme_stylebox_override("panel",menu.skin(Color("#101e38"),Color("#bc965c"),7.))
	var stack:=VBoxContainer.new()
	screen.add_child(stack)
	var top:=HBoxContainer.new()
	stack.add_child(top)
	menu.button(top,"Zur Lobby",hide_map)
	menu.button(top,"Hauptquartier",func():guest.focus=guest.home;guest.update_camera())
	map_tool=menu.option(top,["Karte bewegen","Fahne setzen","Weg zwischen Fahnen","Betrieb anhalten / starten","Palisade bestellen","Gebäude abreißen · 2 Klicks"])
	map_tool.item_selected.connect(func(_i):first_flag=-1;demolition=-1;reset_pick())
	var fleet:=MenuButton.new()
	fleet.text="Reich"
	top.add_child(fleet)
	for item in ["Schiff bauen","Expedition","Frachtfahrt","Segen","Beförderungen wechseln"]:fleet.get_popup().add_item(item)
	fleet.get_popup().index_pressed.connect(func(i):command("council",i,0))
	overview=menu.text(top,"",15,Color("#ebc778"))
	overview.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	overview.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	guest=View.new()
	stack.add_child(guest)
	guest.size_flags_vertical=Control.SIZE_EXPAND_FILL
	guest.setup(self)
	var row:=HBoxContainer.new()
	stack.add_child(row)
	row.alignment=BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation",30)
	local_stats=menu.text(row,"",15)
	local_stats.custom_minimum_size.x=420
	partner_controls=VBoxContainer.new()
	row.add_child(partner_controls)
	partner_controls.custom_minimum_size.x=420
	army=HBoxContainer.new()
	partner_controls.add_child(army)
	sources=menu.option(army,[])
	targets=menu.option(army,[])
	troop_count=menu.option(army,["1","2","3"])
	menu.button(army,"Angriff",send_attack)
	army.hide()
	pick=menu.button(partner_controls,"Bauplatz auf Karte wählen",toggle_placement)
	menu.text(row,"Ziehen · Verschieben\nRechts ziehen · Drehen\nMausrad · Zoom",14)
	screen.hide()

func realm():
	return menu.game.rival_controller.ai if duel_mode else menu.game.sim

func set_catalog(c:String):
	if not catalogues.has(c):return
	BUILD=["wood","farm","well","quarry"]
	for type in catalogues[c]:
		if type!="hq" and catalogues[c][type].enabled and not BUILD.has(type):BUILD.append(type)
	if not host and is_instance_valid(kind):
		kind.clear()
		for type in BUILD:
			kind.add_item(catalogues[c][type].name)
			kind.set_item_disabled(kind.item_count-1,not catalogues[c][type].enabled)

func send_attack():
	if sources.selected<0 or targets.selected<0:return
	command("attack",int(sources.get_selected_id()),int(targets.get_selected_id())*4+troop_count.selected+1)

func orders():
	var s=realm()
	var rival=menu.game.rival_controller
	var result_rows:=[[],[]]
	for side in range(2):
		var owner=s if side==0 else s.rival()
		if not owner:continue
		for b in owner.buildings.values():
			if not s.tiles[b.p].seen or not b.occupied or b.get("garrison",[]).is_empty():continue
			result_rows[side].append([b.id,"%s %d (%d)"%[owner.catalogue[b.type].name,b.id,b.garrison.size()]])
	return result_rows

func update_army(rows:Array):
	if rows.size()!=2:return
	var key:=str(rows)
	if key==previous_orders:return
	previous_orders=key
	army.visible=not rows[0].is_empty() and not rows[1].is_empty()
	for side in range(2):
		var box:OptionButton=sources if side==0 else targets
		var selected:=box.get_selected_id()
		box.clear()
		for entry in rows[side]:
			box.add_item(str(entry[1]),int(entry[0]))
			if int(entry[0])==selected:box.select(box.item_count-1)

func show_map():
	if host or partner!=1 or not guest.ready_map:return
	screen.show()
	Engine.max_fps=menu.prior_fps
	controls.reparent(partner_controls)
	partner_controls.move_child(controls,0)

func reset_pick():
	if selected_site:toggle_placement()

func map_click(p:Vector2i):
	if not guest.landscape.sim.tiles.has(p):return
	var cell=View.packed_cell(p)
	match map_tool.selected:
		1:command("flag",cell,0)
		2:
			if not guest.landscape.sim.flags.has(p):
				overview.text="Bitte eine Fahne anklicken"
				return
			if first_flag<0:
				first_flag=cell
				overview.text="Jetzt die Zielfahne anklicken"
				return
			command("road",first_flag,cell)
		3:command("pause",cell,0)
		4:command("palisade",cell,0)
		5:
			if demolition!=cell:
				demolition=cell
				overview.text="Zum Abriss nochmals dieselbe Stelle anklicken"
				return
			command("remove",cell,0)
	first_flag=-1
	demolition=-1
	map_tool.select(0)

func toggle_placement():
	selected_site=not selected_site
	if selected_site:map_tool.select(0)
	pick.text="Grundstück anklicken · Abbrechen" if selected_site else "Bauplatz auf Karte wählen"

func place_here(p:Vector2i):
	if selected_site and guest.landscape.sim.tiles.has(p):
		command("site",kind.selected,View.packed_cell(p))
		toggle_placement()

func hide_map():
	first_flag=-1
	demolition=-1
	map_tool.select(0)
	if screen.visible and menu.open_flag and DisplayServer.get_name()!="headless" and (menu.prior_fps==0 or menu.prior_fps>30):Engine.max_fps=30
	if selected_site:toggle_placement()
	if screen.visible and is_instance_valid(controls) and is_instance_valid(normal_controls):
		controls.reparent(normal_controls)
		normal_controls.move_child(controls,stats.get_index()+1)
	screen.hide()

func build(parent):
	normal_controls=parent
	menu.text(parent,"Gemeinsame Siedlung im vertrauten lokalen Netzwerk\nGefecht starten und M drücken, um zwei Reiche zu spielen.",14)
	var ip:=LineEdit.new()
	ip.placeholder_text="Lokale IP des Gastgebers"
	parent.add_child(ip)
	var code:=LineEdit.new()
	code.placeholder_text="Sechsstelliger Raumcode"
	code.max_length=6
	code.text_submitted.connect(func(value):join(ip.text.strip_edges(),value.strip_edges()))
	parent.add_child(code)
	var row:=HBoxContainer.new()
	parent.add_child(row)
	menu.button(row,"Koop starten",start_host)
	takeover=menu.button(row,"Zwei Reiche",func():start_host(true))
	takeover.disabled=not menu.game.rival_controller.active
	takeover.tooltip_text="Gast übernimmt das Gegenreich der laufenden KI-Partie."
	menu.button(row,"Beitreten",func():join(ip.text.strip_edges(),code.text))
	menu.button(row,"Trennen",stop)
	message=menu.text(parent,status,14)
	message.custom_minimum_size.x=495
	message.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	stats=menu.text(parent,snapshot,14)
	controls=VBoxContainer.new()
	parent.add_child(controls)
	var priority:=HBoxContainer.new()
	controls.add_child(priority)
	var goods:OptionButton=menu.option(priority,NAMES)
	menu.button(priority,"Früher",func():command("priority",goods.selected,1))
	menu.button(priority,"Später",func():command("priority",goods.selected,-1))
	var construction:=HBoxContainer.new()
	controls.add_child(construction)
	kind=menu.option(construction,["Holzfäller","Hof","Brunnen","Steinbruch"])
	menu.button(construction,"Automatisch platzieren",func():command("build",kind.selected,0))
	if remote_culture!="":set_catalog(remote_culture)
	controls.visible=partner!=0 and not host
	scene_button=menu.button(parent,"3D-Karte öffnen",show_map)
	scene_button.hide()
	play=menu.button(parent,"Zur Karte",menu.close_menu)

func stop():
	if host and duel_mode:menu.game.rival_controller.guest_controlled=false
	duel_mode=false
	remote_culture=""
	army.hide()
	previous_orders=""
	hide_map()
	last_world=""
	last_struct_key=""
	last_map_send=0
	cooldown=0
	pending_cmds.clear()
	guest.move_people([])
	guest.ready_map=false
	if peer:peer.close()
	peer=null
	partner=0
	host=false
	deadline=0
	pending=0
	status="Nicht verbunden"
	snapshot=""
	result=""
	pin=""

func start_host(separate:bool=false):
	stop()
	if menu!=null and menu.game!=null and menu.game.has_method("is_walk_mode") and menu.game.is_walk_mode():
		menu.game.player_avatar.exit()
	if separate and not menu.game.rival_controller.active:
		status="Zuerst ein Gefecht starten"
		return
	duel_mode=separate
	event_cursor=menu.game.rival_controller.events.size()
	set_catalog(realm().culture)
	peer=ENetMultiplayerPeer.new()
	if peer.create_server(PORT,1)!=OK:
		stop()
		status="UDP-Port 28426 belegt"
		return
	host=true
	pin=str(100000+Crypto.new().generate_random_bytes(4).decode_u32(0)%900000)
	var addresses:=PackedStringArray()
	for a in IP.get_local_addresses():
		if a.is_valid_ip_address() and a.contains(".") and not a.contains(":") and not a.begins_with("127."):addresses.append(a)
	status="Raum "+pin+"  ·  "+", ".join(addresses)+"\nGast einladen und „Zur Karte“ wählen."
	peer.peer_connected.connect(func(_id):pending=_id;deadline=Time.get_ticks_msec()+12000)
	peer.peer_disconnected.connect(func(_id):
		if duel_mode:menu.game.rival_controller.guest_controlled=false
		last_world="";pending=0;partner=0;status="Gast getrennt · Raum "+pin+" · "+", ".join(addresses))

func join(ip:String,code:String):
	if not ip.is_valid_ip_address() or code.length()!=6 or not code.is_valid_int() or not code.substr(0,1).is_valid_int():
		status="Bitte IP und Raumcode prüfen"
		return
	stop()
	if menu!=null and menu.game!=null and menu.game.has_method("is_walk_mode") and menu.game.is_walk_mode():
		menu.game.player_avatar.exit()
	peer=ENetMultiplayerPeer.new()
	if peer.create_client(ip,PORT)!=OK:
		stop()
		status="Verbindung fehlgeschlagen"
		return
	pin=code
	status="Verbinde …"
	deadline=Time.get_ticks_msec()+12000
	peer.peer_connected.connect(func(id):send(id,["join",pin]))

func send(id:int,data:Array):
	if peer==null:return
	peer.set_target_peer(id)
	peer.put_packet(JSON.stringify(data).to_utf8_buffer())

func command(op:String,index:int,delta:int):
	if peer and not host and partner==1:send(1,[op,index,delta])

func receive(id:int,data:Array):
	if data.size()<2:return
	if not host:
		if id==1 and partner==1 and data[1] is Array:
			if data[0]=="map":
				guest.refresh(data[1])
				if guest.culture!=remote_culture:
					remote_culture=guest.culture
					set_catalog(remote_culture)
			if data[0]=="orders":update_army(data[1])
			if data[0]=="traffic":guest.move_people(data[1])
			return
		if id==1 and data[0]=="state" and data[1] is String:
			partner=1
			status="Verbunden · Waren und Bauaufträge"
			snapshot=data[1].left(500)
		return
	if partner==0:
		if data[0]=="join" and data[1]==pin:
			partner=id
			if duel_mode:menu.game.rival_controller.guest_controlled=true
			last_world=""
			status="Gast verbunden · Zur Karte wechseln"
			next_send=0
		else:peer.disconnect_peer(id)
		return
	if id!=partner or data.size()<3 or typeof(data[1])!=TYPE_FLOAT or typeof(data[2])!=TYPE_FLOAT:return
	if Time.get_ticks_msec()<cooldown:
		if pending_cmds.size()<16:pending_cmds.append([id,data.duplicate()])
		return
	cooldown=Time.get_ticks_msec()+120
	var s=realm()
	var i:=int(data[1])
	if menu.open_flag:
		result="Gastgeber ist im Menü"
	elif data[0]=="council" and i>=0 and i<ORDERS.size():
		result=preload("res://realms.gd").command(s,ORDERS[i])
	elif data[0] in ["flag","road","pause","palisade","remove"] and i>=0 and i<65536:
		var cell=View.cell(i)
		if not s.tiles.has(cell) or not s.tiles[cell].seen:return
		var first:int=s.next_carrier_id
		if data[0]=="flag":
			result="Fahne gesetzt" if s.add_flag(cell) else "Keine freie Stelle"
		elif data[0]=="road":
			if data[2]<0 or data[2]>=65536:return
			var goal=View.cell(data[2])
			if not s.flags.has(cell) or not s.flags.has(goal):return
			var route=menu.game.route_between(s,[cell],goal)
			result="Weg verbunden" if s.connect_road(route) else "Kein freier Weg"
		else:
			var id_site:int=s.occupied.get(cell,0)
			if id_site<=1 or not s.buildings.has(id_site):return
			var site=s.buildings[id_site]
			if data[0]=="remove":result=s.dismantle(id_site)
			elif data[0]=="palisade" and s.military.garrisons.has(site.type):result=s.fortify(site)
			elif data[0]=="pause" and site.done and not s.military.garrisons.has(site.type):
				site.paused=not site.get("paused",false)
				result="Betrieb pausiert" if site.paused else "Betrieb aktiv"
		if first!=s.next_carrier_id:s.dispatch_new(first)
	elif data[0]=="attack" and menu.game.rival_controller.active and data[2]>0 and data[2]<400000:
		var target_id:int=int(data[2])/4
		var number:int=int(data[3]) if data.size()>=4 and typeof(data[3]) in [TYPE_INT,TYPE_FLOAT] else int(data[2])%4
		if number<=0:return
		result=menu.game.rival_controller.launch(2 if duel_mode else 1,i,target_id,number)
		if result=="":result="Angriff beginnt"
	elif data[0]=="priority" and i>=0 and i<GOODS.size() and absf(data[2])==1.:
		s.adjust_priority(GOODS[i],int(data[2]))
		result="Priorität geändert"
	elif data[0] in ["site","build"] and i>=0 and i<BUILD.size():
		if not s.catalogue.has(BUILD[i]) or not s.catalogue[BUILD[i]].enabled:return
		var planner=preload("res://ai_controller.gd").new()
		planner.ai=s
		var first:int=s.next_carrier_id
		var ok:=false
		if data[0]=="build":ok=planner.try_build(BUILD[i])
		elif data[2]>=0 and data[2]<65536:
			var target:=View.cell(data[2])
			for rotation in range(6):
				if not s.tiles.has(target) or not s.tiles[target].seen or s.placement(BUILD[i],target,rotation)!="":continue
				var fp:Dictionary=s.footprint(BUILD[i],target,rotation)
				var attached:bool=s.flags.has(fp.flag) or s.road_cells.has(fp.flag)
				var path:Array=[fp.flag] if attached else planner.route_to_network(fp.flag,fp.cells)
				if path.is_empty():continue
				var placed:int=s.place(BUILD[i],target,rotation)
				if placed>0:
					ok=attached or s.connect_road(path)
					if ok:break
					s.dismantle(placed)
					s.flags.erase(fp.flag)
					s.reserved.erase(fp.flag)
		if ok:
			s.dispatch_new(first)
			result="Bauauftrag angenommen"
		else:result="Kein geeigneter Bauplatz"
	next_send=0

func _process(_dt):
	if peer:
		peer.poll()
		var now:=Time.get_ticks_msec()
		if not host and (peer.get_connection_status()==MultiplayerPeer.CONNECTION_DISCONNECTED or (partner==0 and now>deadline)):
			stop()
			status="Getrennt · IP und Raumcode prüfen"
		elif host and partner==0 and deadline>0 and now>deadline:
			if pending!=0:peer.disconnect_peer(pending)
			deadline=0
		if peer:
			if not pending_cmds.is_empty() and now>=cooldown:
				var queued:Array=pending_cmds.pop_front()
				receive(int(queued[0]),queued[1])
			for n in range(mini(16,peer.get_available_packet_count())):
				var id:=peer.get_packet_peer()
				var bytes:=peer.get_packet()
				if bytes.size()>(4194304 if not host and id==1 and partner==1 else 2048):continue
				var data=JSON.parse_string(bytes.get_string_from_utf8())
				if data is Array:receive(id,data)
		if host and partner!=0 and now>=next_send:
			next_send=now+500
			var s=realm()
			if s==null:
				stop()
				return
			var lines:=("Gegenreich   ·   " if duel_mode else "Koop   ·   ")+"Gebäude %d    Wege %d    Spielzeit %d s\n"%[s.buildings.size(),s.roads.size(),int(s.simulation_ticks/10.)]
			for i in range(GOODS.size()):
				lines+=NAMES[i]+"   %d     Priorität %+d\n"%[s.stock.get(GOODS[i],0),s.transport_priorities.get(GOODS[i],0)]
			var controller=menu.game.rival_controller
			while event_cursor<controller.events.size():
				var event:Dictionary=controller.events[event_cursor]
				event_cursor+=1
				if event.type in ["capture","repelled"]:
					var won:bool=(event.side==(2 if duel_mode else 1))==(event.type=="capture")
					result=("Sieg" if won else "Niederlage")+(" · Posten erobert" if event.type=="capture" else " · Angriff abgewehrt")
			var ending=preload("res://realms.gd").state(s).result
			send(partner,["state",lines+(ending if ending!="" else result)])
			if menu.game.rival_controller.active:send(partner,["orders",orders()])
			var struct_key:=str([s.terrain_epoch,s.buildings.size(),s.roads.size(),s.flags.size()])
			var key:=str([s.rival().revision if s.rival() else 0,s.revision,s.decor_epoch,struct_key])
			if struct_key!=last_struct_key or (key!=last_world and now-last_map_send>=2000):
				send(partner,["map",View.describe(s)])
				last_world=key
				last_struct_key=struct_key
				last_map_send=now
		if host and partner!=0 and now>=next_people:
			next_people=now+200
			send(partner,["traffic",View.traffic(realm(),menu.game.rival_controller,2 if duel_mode else 1)])
	if is_instance_valid(message):
		if message.text!=status:message.text=status
		if stats.text!=snapshot:stats.text=snapshot
		controls.visible=not host and partner==1
		play.visible=host
		scene_button.visible=not host and partner==1
		scene_button.disabled=not guest.ready_map
		if snapshot!="" and local_stats.get_meta("last","")!=snapshot:
			local_stats.set_meta("last",snapshot)
			var parts:=snapshot.split("\n")
			if parts.size()==8:
				overview.text=parts[0]+("     ·     "+parts[7] if parts[7]!="" else "")
				local_stats.text=""
				for i in range(1,4):
					if i>1:local_stats.text+="\n"
					local_stats.text+=parts[i]+"      ·      "+parts[i+3]
