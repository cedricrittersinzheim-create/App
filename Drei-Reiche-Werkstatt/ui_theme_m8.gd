extends RefCounted
## Original native UI styling. No external fonts or raster assets required.
const INK=Color("#21150f")
const OAK=Color("#442a19")
const GOLD=Color("#efc47b")
const LIGHT=Color("#f0e5c7")
const MUTED=Color("#e1c9a3")
const ACCENT=Color("#f4b759")

static func box(bg:Color,border:Color,pad:float=8.,radius:int=4,stroke:int=1)->StyleBoxFlat:
	var s:=StyleBoxFlat.new()
	s.bg_color=bg
	s.border_color=border
	s.set_border_width_all(stroke)
	s.set_corner_radius_all(radius)
	s.content_margin_left=pad;s.content_margin_right=pad
	s.content_margin_top=pad;s.content_margin_bottom=pad
	return s

static func panel(pad:float=9.)->StyleBoxFlat:
	var s:=box(Color("#26170ff4"),Color("#bd8746"),pad,10,2)
	s.shadow_color=Color("#050d0c77");s.shadow_size=4;s.shadow_offset=Vector2(2,3)
	return s

static func title_font()->Font:
	var serif:=SystemFont.new()
	serif.font_names=PackedStringArray(["Georgia","DejaVu Serif","Noto Serif"])
	return serif

static func create()->Theme:
	var t:=Theme.new()
	t.default_font_size=14
	var normal:=box(Color("#49301e"),Color("#956738"),5.,4,1)
	var hover:=box(Color("#754322"),GOLD,5.,4,1)
	var pressed:=box(Color("#97471e"),Color("#e0c58a"),5.,4,1)
	var disabled:=box(Color("#302218"),Color("#594433"),5.,4,1)
	var focus:=box(Color(0,0,0,0),Color("#efdba8"),0.,4,2)
	focus.draw_center=false
	for kind in ["Button","OptionButton","CheckButton"]:
		t.set_stylebox("normal",kind,normal)
		t.set_stylebox("hover",kind,hover)
		t.set_stylebox("pressed",kind,pressed)
		t.set_stylebox("disabled",kind,disabled)
		t.set_stylebox("focus",kind,focus)
		t.set_color("font_color",kind,LIGHT)
		t.set_color("font_hover_color",kind,Color("#fff5d5"))
		t.set_color("font_pressed_color",kind,Color("#fff2c4"))
		t.set_color("font_focus_color",kind,LIGHT)
		t.set_color("font_disabled_color",kind,Color("#809181"))
		t.set_constant("h_separation",kind,6)
	t.set_stylebox("panel","PanelContainer",panel())
	t.set_stylebox("panel","PopupMenu",panel(5.))
	t.set_stylebox("hover","PopupMenu",pressed)
	t.set_color("font_color","PopupMenu",LIGHT)
	t.set_color("font_hover_color","PopupMenu",Color("#fff2c4"))
	t.set_color("font_disabled_color","PopupMenu",Color("#819184"))
	t.set_constant("v_separation","PopupMenu",5)
	t.set_stylebox("normal","LineEdit",normal)
	t.set_stylebox("focus","LineEdit",focus)
	t.set_color("font_color","LineEdit",LIGHT)
	t.set_color("font_placeholder_color","LineEdit",MUTED)
	t.set_color("caret_color","LineEdit",GOLD)
	t.set_color("selection_color","LineEdit",Color("#5c765c"))
	t.set_color("font_color","Label",LIGHT)
	t.set_stylebox("slider","HSlider",box(Color("#12211b"),Color("#85714b"),3.,3))
	t.set_stylebox("grabber_area","HSlider",box(Color("#a68b55"),Color("#d1b16e"),3.,3))
	t.set_stylebox("grabber_area_highlight","HSlider",box(Color("#d4ae63"),Color("#f2d89e"),3.,3))
	t.set_constant("separation","VBoxContainer",5)
	t.set_constant("separation","HBoxContainer",5)
	return t
