extends RefCounted

const LABELS={"axe":"Axt","hoe":"Hacke","pickaxe":"Spitzhacke","spade":"Spaten","saw":"Säge","tongs":"Zange","net":"Fischernetz","bucket":"Eimer","horn":"Horn","knife":"Messer","milltool":"Mühlwerkzeug","needle":"Nadel","oven_tool":"Brotschieber"}
const STEEL=Color("#d5e0d9")
const OAK=Color("#ca854b")
const GOLD=Color("#f5bf5f")
const DARK=Color("#573523")
static func draw(g:Control,c:Vector2,key:String):
	var k=minf(g.size.x,g.size.y)/25.
	g.draw_set_transform(c,0.,Vector2(k,k))
	match key:
		"bucket":
			g.draw_arc(Vector2(0,-2),7,PI,TAU,16,STEEL,1.7,true)
			g.draw_colored_polygon(PackedVector2Array([Vector2(-8,-3),Vector2(8,-3),Vector2(6,9),Vector2(-6,9)]),OAK)
			for y in [0,6]:g.draw_line(Vector2(-7,y),Vector2(7,y),STEEL,1.7)
		"milltool":
			g.draw_circle(Vector2.ZERO,9,STEEL)
			for i in 8:g.draw_line(Vector2.from_angle(i*PI/4)*4,Vector2.from_angle(i*PI/4+.34)*9,DARK,1.4,true)
			g.draw_circle(Vector2.ZERO,3,DARK)
		"horn":
			g.draw_colored_polygon(PackedVector2Array([Vector2(-10,6),Vector2(-1,4),Vector2(3,-1),Vector2(3,-10),Vector2(11,-7),Vector2(7,3),Vector2(1,8),Vector2(-9,8)]),GOLD)
			g.draw_line(Vector2(2,-10),Vector2(11,-7),STEEL,3,true)
		"tongs":
			for x in [-1,1]:
				g.draw_polyline(PackedVector2Array([Vector2(5*x,10),Vector2(-4*x,-5),Vector2(-2*x,-10)]),STEEL,2.4,true)
			g.draw_circle(Vector2(0,1),2,GOLD)
		"needle":
			g.draw_line(Vector2(-8,10),Vector2(6,-6),STEEL,1.7,true)
			g.draw_circle(Vector2(7,-7),2.6,STEEL,false,1.5,true)
			g.draw_arc(Vector2(-2,-4),8,2.,5.8,20,GOLD,1.4,true)
		_:
			g.draw_set_transform(c,.65,Vector2(k,k))
			g.draw_line(Vector2(0,12),Vector2(0,-7),OAK,3,true)
			match key:
				"pickaxe":g.draw_arc(Vector2(0,5),12,3.8,5.62,18,STEEL,3,true)
				"axe","hoe":
					g.draw_rect(Rect2(-3,-8,8,4),STEEL)
					g.draw_rect(Rect2(4,-9,4,10 if key=="hoe" else 7),STEEL)
				"net":
					g.draw_circle(Vector2(0,-5),6,GOLD,false,1.8,true)
					for i in [-3,0,3]:
						g.draw_line(Vector2(i,-10),Vector2(i,0),STEEL,.8,true)
						g.draw_line(Vector2(-5,i-5),Vector2(5,i-5),STEEL,.8,true)
				"saw":
					g.draw_rect(Rect2(-3,-11,5,16),STEEL)
					for j in 5:g.draw_line(Vector2(2,-10+j*3),Vector2(4,-8+j*3),STEEL,1.7)
				"knife":g.draw_colored_polygon(PackedVector2Array([Vector2(-2,4),Vector2(-2,-12),Vector2(3,-6),Vector2(3,4)]),STEEL)
				_:g.draw_rect(Rect2(-5,-11,10,11),STEEL if key=="spade" else GOLD)
