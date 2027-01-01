extends Button
var icon_id:=""
var big:=false
const GOLD=Color("#efc878")
const IVORY=Color("#fff0bd")
const DARK=Color("#271409")
func _ready():
	flat=true
	mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	for state in ["normal","hover","pressed","focus","disabled","hover_pressed"]:
		add_theme_stylebox_override(state,StyleBoxEmpty.new())
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	button_up.connect(queue_redraw)
	button_down.connect(queue_redraw)

func _has_point(p:Vector2)->bool:
	return p.distance_to(size*.5)<=size.x*.5

static func rim(canvas:Control,c:Vector2,r:float):
	var deep:=Color("#351909")
	canvas.draw_circle(c+Vector2(1,3),r+1,Color("#10090599"),true,-1,true)
	canvas.draw_circle(c,r,deep,true,-1,true)
	for band in [[1.,GOLD,1.5],[3.5,Color("#a56832"),3.],[6.,Color("#f4cd80"),1.4],[8.,deep,2.]]:
		canvas.draw_arc(c,r-band[0],0,TAU,120,band[1],band[2],true)
	canvas.draw_arc(c,r-3.,PI,TAU,64,IVORY,1.,true)
	for i in range(32):
		var p:=c+Vector2.from_angle(i*TAU/32.)*(r-4.)
		canvas.draw_circle(p,1.65,deep)
		canvas.draw_circle(p-Vector2(.35,.5),1.1,GOLD)
	for side in [-1,1]:
		for i in range(5):
			var a:float=-PI*.5+side*(.42+.135*i)
			var n:=Vector2.from_angle(a)
			var tangent:=n.rotated(side*PI*.5)
			var p:=c+n*(r+.3)
			var points:=PackedVector2Array([p-tangent*7.,p+n*5.-tangent*2.,p+n*8.+tangent*8.,p+n*2.+tangent*4.])
			canvas.draw_colored_polygon(points,Color("#b0793e"))
			canvas.draw_polyline(points,IVORY,1.2,true)

func _draw():
	var c:=size*.5
	var r:=c.x
	if big:
		rim(self,c,r)
		draw_circle(c,r-9.,Color("#392514"))
		for i in range(30):
			draw_circle(c,r-10.-i*1.95,Color("#392514").lerp(Color("#ae8344"),i/33.))
		return
	draw_circle(c+Vector2(1,2),r,Color("#170c07bb"),true,-1,true)
	for pair in [[0.,DARK],[1.5,GOLD],[3.,Color("#8d5427")],[5.,IVORY],[6.,Color("#211519")]]:
		draw_circle(c,r-pair[0],pair[1],true,-1,true)
	var blue:=Color("#263853") if not is_hovered() else Color("#67542b")
	draw_circle(c,r-7,blue,true,-1,true)
	draw_arc(c,r-8,PI,TAU,30,Color("#90a4bd"),1.3,true)
	draw_set_transform(c,0.,Vector2.ONE*(.89 if button_pressed else 1.))
	match icon_id:
		"build":
			draw_rect(Rect2(-8,-2,16,11),IVORY)
			draw_rect(Rect2(-2,3,5,6),DARK)
			draw_colored_polygon(PackedVector2Array([Vector2(-12,0),Vector2(0,-11),Vector2(12,0)]),Color("#ed7840"))
			draw_line(Vector2(-11,0),Vector2(0,-10),GOLD,2.,true)
		"flag":
			draw_line(Vector2(-6,11),Vector2(-6,-11),GOLD,2.,true)
			draw_colored_polygon(PackedVector2Array([Vector2(-5,-10),Vector2(11,-7),Vector2(-5,2)]),Color("#ea5342"))
		"road":
			for i in range(6):draw_circle(Vector2(-8+i*3,8-i*3+sin(i*1.2)*3),2.5,GOLD)
		"attack":
			for s in [-1,1]:
				draw_line(Vector2(-9*s,10),Vector2(10*s,-10),IVORY,2.8,true)
				draw_line(Vector2(-10*s,2),Vector2(-2*s,10),GOLD,2.7,true)
		"goods":
			draw_rect(Rect2(-10,-6,20,15),Color("#ac5727"))
			draw_rect(Rect2(-10,-6,20,15),GOLD,false,1.8)
			draw_line(Vector2(-10,0),Vector2(10,0),GOLD,2.)
			draw_rect(Rect2(-2,-2,4,6),IVORY)
		"view":
			draw_polyline(PackedVector2Array([Vector2(-11,7),Vector2(-3,-8),Vector2(2,1),Vector2(6,-4),Vector2(11,7)]),Color("#84cf8d"),3.,true)
			draw_line(Vector2(-10,9),Vector2(11,9),IVORY,1.6)
		"home":
			draw_circle(Vector2.ZERO,8.,IVORY,false,2.,true)
			for i in range(4):draw_line(Vector2.from_angle(i*PI*.5)*5,Vector2.from_angle(i*PI*.5)*12,GOLD,2.)
		"prev","next":
			var s:=1 if icon_id=="next" else -1
			draw_colored_polygon(PackedVector2Array([Vector2(-5*s,-9),Vector2(7*s,0),Vector2(-5*s,9)]),GOLD)
		"speed":
			for x in [-9,1]:draw_colored_polygon(PackedVector2Array([Vector2(x,-8),Vector2(x+9,0),Vector2(x,8)]),GOLD)
