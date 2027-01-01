extends Control
const Pack=preload("res://werkstatt.gd")
const Ui=preload("res://ui_theme_m8.gd")
var menu
var sheet:PanelContainer
var body:VBoxContainer
var resume:Button
var network
var music
var entered:=false

func setup(m):
	menu=m
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter=MOUSE_FILTER_IGNORE
	if DisplayServer.get_name()!="headless":
		var shade:=TextureRect.new()
		add_child(shade)
		shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		shade.anchor_left=.806
		shade.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		var bridge_tex:Texture2D=load("res://bridge.jpg") if ResourceLoader.exists("res://bridge.jpg") else null
		if bridge_tex!=null:shade.texture=ImageTexture.create_from_image(bridge_tex.get_image().get_region(Rect2i(802,29,227,662)))
	var rail:=TextureRect.new()
	add_child(rail)
	rail.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	rail.anchor_left=.806
	var gradient:=GradientTexture2D.new()
	gradient.fill_to=Vector2(0,1)
	gradient.gradient=Gradient.new()
	gradient.gradient.offsets=PackedFloat32Array([0.,.24,.72,1.])
	gradient.gradient.colors=PackedColorArray([Color("#051126"),Color("#173567dc"),Color("#102340bf"),Color("#030b19")])
	rail.texture=gradient
	rail.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	var line:=ColorRect.new()
	rail.add_child(line)
	line.set_anchors_and_offsets_preset(PRESET_LEFT_WIDE)
	line.offset_right=2
	line.color=Color("#b09b68")
	var choices:Array=[["EINZELSPIELER",solo],["ENDLOSSPIEL",endless_start],["KÜSTENSTART",func():menu.game.open_coast()],["SPIELSTÄNDE",slots],["LOBBY",lobby],["EINSTELLUNGEN",settings],["CREDITS",credits],["SPIEL BEENDEN",exit_game],["FORTSETZEN",resume_game]]
	for i in range(choices.size()):
		var b:Button=m.button(rail,choices[i][0],choices[i][1])
		b.name=choices[i][0]
		b.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
		b.anchor_top=.015+.079*i
		b.anchor_bottom=b.anchor_top+.062
		b.add_theme_font_override("font",Ui.title_font())
		b.add_theme_font_size_override("font_size",16)
		b.add_theme_color_override("font_color",Color("#f9d487"))
		b.add_theme_color_override("font_hover_color",Color("#fff6cf"))
		b.add_theme_color_override("font_outline_color",Color("#241608"))
		b.add_theme_constant_override("outline_size",4)
		for state in ["normal","hover","pressed","focus"]:
			b.add_theme_stylebox_override(state,StyleBoxEmpty.new() if state=="normal" else Ui.box(Color("#ac813435"),Color("#d4ae6355"),1.,0,1))
		resume=b
	resume.hide()
	var logo:Label=m.text(rail,"Drei\nReiche",43,Color("#f8ecd0"))
	logo.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	logo.offset_top=-166
	logo.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	logo.add_theme_font_override("font",Ui.title_font())
	logo.add_theme_color_override("font_outline_color",Color("#120d08"))
	logo.add_theme_constant_override("outline_size",6)
	var footer:Label=m.text(rail,"◆    W E R K S T A T T    ◆",13,Color("#e4bf81"))
	footer.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	footer.offset_top=-44
	footer.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var center:=CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	center.anchor_right=.806
	center.mouse_filter=MOUSE_FILTER_IGNORE
	sheet=PanelContainer.new()
	center.add_child(sheet)
	sheet.custom_minimum_size.x=530
	sheet.add_theme_stylebox_override("panel",m.skin(Color("#101e38fa"),Color("#c1a263"),22.))
	body=VBoxContainer.new()
	sheet.add_child(body)
	body.add_theme_constant_override("separation",12)
	sheet.hide()
	network=preload("res://coop.gd").new()
	add_child(network)
	network.setup(m)
	music=preload("res://score.gd").new()
	add_child(music)
	music.setup(m)

func home():
	menu.menu_panel.hide()
	sheet.hide()
	resume.visible=entered
	if menu.settings_panel.get_parent()==body:menu.settings_panel.reparent(menu.action_label.get_parent())
	menu.settings_panel.hide()

func page(title:String):
	home()
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	sheet.show()
	preload("res://info_window.gd").bar(body,title.to_upper(),home)

func solo():
	home()
	menu.menu_panel.show()

func endless_start():
	solo()
	menu.select_mode("endless")

func settings():
	page("Einstellungen")
	menu.settings_panel.reparent(body)
	menu.settings_panel.show()
	var check:=CheckButton.new()
	body.add_child(check)
	check.text="Musik"
	check.button_pressed=music.enabled
	check.toggled.connect(music.enable)
	var packs:=HBoxContainer.new()
	body.add_child(packs)
	menu.button(packs,"Paketordner",func():OS.shell_open(ProjectSettings.globalize_path(Pack.ROOT)))
	var report:Label=menu.text(packs,Pack.audit(),13)
	report.tooltip_text="\n".join(Pack.issues)
	var quality:=CheckButton.new()
	body.add_child(quality)
	quality.text="Metal Pro · indirektes Licht und Spiegelungen ab Neustart"
	quality.button_pressed=FileAccess.file_exists("user://forward-plus")
	quality.toggled.connect(func(on):
		if on:
			var file:=FileAccess.open("user://forward-plus",FileAccess.WRITE)
			if file:file.store_line("forward_plus")
			else:quality.set_pressed_no_signal(false)
		else:DirAccess.remove_absolute(ProjectSettings.globalize_path("user://forward-plus")))
	var line:=HBoxContainer.new()
	body.add_child(line)
	var devices:=Array(AudioServer.get_output_device_list())
	var output:OptionButton=menu.option(line,devices)
	output.select(devices.find(AudioServer.output_device))
	output.item_selected.connect(func(i):AudioServer.output_device=devices[i])
	var probe:=AudioStreamPlayer.new()
	line.add_child(probe)
	probe.volume_db=-10.
	var test:Button=menu.button(line,"Ton testen",func():probe.play())
	test.disabled=not menu.game.audio_controller.streams.has("hammer")
	if not test.disabled:probe.stream=menu.game.audio_controller.streams.hammer
	menu.button(body,"Zurück",home)

func credits():
	page("Drei Reiche")
	menu.text(body,"Alpenbund   ◆   Hochlandclans   ◆   Flussreich\n\nEntwicklung mit Godot 4.8\nMusik und Geräusche für Drei Reiche\nBrückenmotiv aus deiner Bildvorlage\nDie Siedler – Aufbruch der Kulturen",16)
	menu.button(body,"Zurück",home)

func exit_game():
	page("Spiel beenden?")
	menu.text(body,"Ungespeicherter Fortschritt geht verloren.")
	menu.button(body,"Beenden",shutdown_game)
	menu.button(body,"Zurück",home)

func resume_game():
	home()
	menu.close_menu()

func lobby():
	page("Lobby   ·   LAN-Koop")
	network.build(body)
	menu.button(body,"Zurück",home)

var closing:=false
func shutdown_game():
	if closing:return
	closing=true
	var tree:=get_tree()
	menu.game.process_mode=Node.PROCESS_MODE_DISABLED
	if is_instance_valid(menu.game.audio_controller):menu.game.audio_controller.shutdown()

	network.stop()
	music.stop()
	music.stream=null
	await tree.create_timer(.35,true,false,true).timeout
	menu.game.queue_free()
	tree.create_timer(.25,true,false,true).timeout.connect(tree.quit)

func slots():
	page("Spielstände")
	for i in 4:
		var file:="user://slot%d.save"%i
		var title:="Automatische Sicherung" if i==0 else "Spielstand %d"%i
		var exists:=FileAccess.file_exists(file)
		var stamp:="leer"
		if exists:stamp=Time.get_datetime_string_from_unix_time(FileAccess.get_modified_time(file),true)+" UTC"
		var b=menu.button(body,title+"   ·   "+stamp,restore_slot.bind(file))
		b.disabled=not exists
		if exists and FileAccess.file_exists(file+".png"):
			var img:=Image.load_from_file(file+".png")
			if img and not img.is_empty():
				img.resize(92,58)
				b.icon=ImageTexture.create_from_image(img)
	menu.button(body,"Zurück",home)

func restore_slot(file):
	if network.peer:network.stop()
	var old=menu.game.sim
	menu.game.load_saved_world(file)
	if old!=menu.game.sim:
		home()
		menu.close_menu()
		menu.game.current_speed=1.
	else:menu.text(body,"Spielstand konnte nicht geladen werden.")
