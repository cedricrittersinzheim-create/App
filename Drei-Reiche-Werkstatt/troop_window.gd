extends PanelContainer
const Info=preload("res://info_window.gd")
const Ui=preload("res://ui_theme_m8.gd")
var counts:Array=[]
var totals:Array=[]
var location:Label
var footer:Label
var site_id=-1

class Badge extends Control:
	var level:int
	func _init(n:int):
		level=n
		custom_minimum_size=Vector2(44,44)
	func _draw():
		var ink=Color("#ffcc54") if level else Color("#44daca")
		draw_rect(Rect2(3,2,38,40),Color("#301c15"))
		draw_rect(Rect2(3,2,38,40),ink,false,1.)
		for sign_x in [-1,1]:
			var p=Vector2(22,15)
			var d=Vector2(sign_x,-1)
			if level==0:
				if sign_x<0:continue
				draw_polyline(PackedVector2Array([p+Vector2(-10,-6),p+Vector2(10,14),p+Vector2(8,-4),p+Vector2(-10,-6)]),ink,2,true)
			draw_line(p-d*10,p+d*10,ink,2.5,true)
			draw_line(p-d*5-d.orthogonal()*3,p-d*5+d.orthogonal()*3,ink,2,true)
		for i in level:
			var y=26+i*4
			draw_polyline(PackedVector2Array([Vector2(9,y),Vector2(22,y+4),Vector2(35,y)]),ink,2,true)

func cell(row,caption,width,color):
	var l=Label.new()
	l.text=caption
	l.custom_minimum_size.x=width
	l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_color",color)
	l.add_theme_font_size_override("font_size",15)
	row.add_child(l)
	return l

func setup(rules,close):
	Info.center(self,490)
	var column=VBoxContainer.new()
	add_child(column)
	Info.bar(column,"SOLDATEN",close)
	var body=Info.inset(column)
	location=cell(body,"",0,Ui.GOLD)
	for rank in range(0,maxi(3,int(rules.max_rank))+1):
		var frame=PanelContainer.new()
		body.add_child(frame)
		var bg=Color("#793a21") if not rank else Color("#f4d8b5" if rank%2 else "#dfb28e")
		frame.add_theme_stylebox_override("panel",Ui.box(bg,Color("#99623d"),2.,3,1))
		var row=HBoxContainer.new()
		row.alignment=BoxContainer.ALIGNMENT_CENTER
		frame.add_child(row)
		if rank==0:
			var titles=["Nahkampf","Vor Ort","LP gesamt","Basis / Treffer","Aufstieg"]
			for i in titles.size():cell(row,titles[i],[113,62,85,100,80][i],Color.WHITE)
			continue
		var active=rank<=rules.max_rank
		var ink=Color("#392015")
		row.add_child(Badge.new(rank))
		cell(row,"Rang "+str(rank),65,ink)
		if not active:
			row.modulate.a=.65
			cell(row,"Nicht verfügbar",339,ink)
			continue
		counts.append(cell(row,"0",62,ink))
		totals.append(cell(row,"0",85,ink))
		cell(row,str(int(rules.damage)*rank),100,ink)
		var cost=int(rules.promotion_cost)
		cell(row,("%d Münze"%cost if cost==1 else "%d Münzen"%cost) if rank<rules.max_rank else "–",80,ink)
	var ranged=HBoxContainer.new()
	body.add_child(ranged)
	ranged.add_child(Badge.new(0))
	cell(ranged,"Fernkampf   ·   Nicht verfügbar",300,Color("#81ccc8"))
	cell(body,"Der Basiswert gilt vor dem Kampffaktor.",0,Ui.GOLD)
	footer=cell(Info.bar(column,""),"",0,Color.WHITE)
	footer.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	hide()

func refresh(s,b):
	var reserve=b.type=="hq"
	var units:Array=b.get("veterans",[]) if reserve else b.get("stationed",[]) if b.type=="barracks" else b.get("garrison",[])
	var fresh=maxi(0,int(s.stock.get("soldier",0))-units.size()) if reserve else 0
	location.text=s.catalogue[b.type].name+"   ·   Besatzung vor Ort"
	for i in counts.size():
		var n=fresh if i==0 else 0
		var hp=n*int(s.military.health)
		for unit in units:
			if int(unit.rank)==i+1:
				n+=1
				hp+=int(unit.get("hp",s.military.health))
		counts[i].text=str(n)
		totals[i].text="%d / %d"%[hp,n*s.military.health]
	footer.text="Vor Ort   %d     ·     Zugang erst bei Ankunft"%(units.size()+fresh)
