extends RefCounted
const Ui=preload("res://ui_theme_m8.gd")

class Copper extends PanelContainer:
	func _draw():
		var w:=size.x
		var h:=size.y
		for i in int(h):
			var t:=float(i)/maxf(h,1.)
			var color:=Color("#e99557").lerp(Color("#ac4221"),minf(1.,t*2.)).lerp(Color("#682a18"),t*t)
			draw_line(Vector2(0,i),Vector2(w,i),color)
		for y in [0.,h-1.]:draw_line(Vector2(0,y),Vector2(w,y),Color("#f3c477"),1.5)
		for x in [9.,w-9.]:
			draw_circle(Vector2(x,h/2),3.7,Color("#58240e"))
			draw_circle(Vector2(x,h/2-1),2.6,Color("#ffce78"))

static func bar(parent:Control,caption:String,close:Callable=Callable())->HBoxContainer:
	var band:=Copper.new()
	parent.add_child(band)
	band.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	var row:=HBoxContainer.new()
	band.add_child(row)
	for side in 2:
		var margin:=Control.new()
		margin.custom_minimum_size.x=11
		row.add_child(margin)
		if side==1:break
		if caption!="":
			var title:=Label.new()
			title.text=caption
			title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			title.add_theme_font_override("font",Ui.title_font())
			title.add_theme_font_size_override("font_size",19)
			title.add_theme_color_override("font_color",Color("#ffdf9a"))
			title.add_theme_color_override("font_shadow_color",Color("#291405"))
			title.add_theme_constant_override("shadow_offset_y",2)
			row.add_child(title)
		if close.is_valid():
			var x:=Button.new()
			x.text="×"
			x.tooltip_text="Schließen"
			x.custom_minimum_size=Vector2(30,30)
			x.pressed.connect(close)
			row.add_child(x)
	row.custom_minimum_size.y=39
	return row

static func center(panel:PanelContainer,width:float):
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal=Control.GROW_DIRECTION_BOTH
	panel.grow_vertical=Control.GROW_DIRECTION_BOTH
	panel.custom_minimum_size.x=width
	panel.add_theme_stylebox_override("panel",Ui.panel(6.))
	panel.offset_left=-width/2
	panel.offset_right=width/2
	panel.offset_top=-1
	panel.offset_bottom=1

static func inset(parent:Control)->VBoxContainer:
	var frame:=PanelContainer.new()
	frame.add_theme_stylebox_override("panel",Ui.box(Color("#241710"),Color("#90623c"),10.,4))
	parent.add_child(frame)
	var stack:=VBoxContainer.new()
	stack.add_theme_constant_override("separation",7)
	frame.add_child(stack)
	return stack
