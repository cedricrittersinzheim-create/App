extends RefCounted

# Each building kit uses a single reusable vertex-coloured mesh in model space.
var cache:Dictionary={}
var st:SurfaceTool
var cube:=BoxMesh.new()
var cylinder:=CylinderMesh.new()
var brass:=Color("#e2ac45")
var oak:=Color("#653820")
var stone:=Color("#736455")
var roof:=Color("#843b28")
var cloth:=Color("#37633e")

func _init():
	cylinder.radial_segments=9
	cylinder.rings=0
	cylinder.height=1.

func solid(p:Vector3,size:Vector3,tint:Color,turn:=Vector3.ZERO,round_part:=false):
	var data: Array=(cylinder if round_part else cube).surface_get_arrays(0)
	var rot:=Basis.from_euler(turn)
	var vertices:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array=data[Mesh.ARRAY_NORMAL]
	st.set_color(tint)
	for i in data[Mesh.ARRAY_INDEX]:
		st.set_normal(rot*normals[i])
		st.add_vertex(p+rot*(vertices[i]*size))

func pyramid(p:Vector3,w:float,h:float,col:Color):
	var top:=p+Vector3.UP*h
	for i in range(4):
		var a:=p+Vector3(w,0,w).rotated(Vector3.UP,i*PI*.5)
		var b:=p+Vector3(w,0,w).rotated(Vector3.UP,(i+1)*PI*.5)
		st.set_color(col.lightened(.035*i))
		st.set_normal((a-top).cross(b-top).normalized())
		for v in [b,a,top]:st.add_vertex(v)

func cap(p:Vector3):
	solid(p,Vector3(1.1,.15,1.1),oak)
	for x in [-.38,.38]:
		for z in [-.38,.38]:
			solid(p+Vector3(x,.41,z),Vector3(.1,.85,.1),oak)
	solid(p+Vector3.UP*.43,Vector3(.42,.4,.42),brass,Vector3.ZERO,true)
	solid(p+Vector3.UP*.27,Vector3(.54,.09,.54),brass,Vector3.ZERO,true)
	pyramid(p+Vector3.UP*.81,.69,.83,roof)
	solid(p+Vector3.UP*1.72,Vector3(.083,.4,.083),brass)

func standard(p:Vector3):
	solid(p+Vector3.UP*.94,Vector3(.063,1.88,.063),oak)
	solid(p+Vector3.UP*1.91,Vector3(.11,.14,.11),brass)
	for i in range(7):
		var x:=i*.114
		solid(p+Vector3(x+.06,1.54-.1*x,sin(x*9.)*.085),Vector3(.127,.48-.12*x,.055),brass if i==1 or i==5 else cloth,Vector3(0,-cos(x*9.)*.59,0))

func barrels(p:Vector3):
	for i in range(3):
		var q:=p+Vector3(i*.415,.26,0)
		solid(q,Vector3(.39,.5,.39),Color("#925a2e"),Vector3.ZERO,true)
		for y in [-.145,.145]:
			solid(q+Vector3.UP*y,Vector3(.412,.05,.412),Color("#393536"),Vector3.ZERO,true)

func compose(kind:String,culture:String,d:Vector3):
	roof={"alpine":Color("#602619"),"river":Color("#14596c"),"highland":Color("#393344")}[culture]
	cloth={"alpine":Color("#245837"),"river":Color("#1a7982"),"highland":Color("#653141")}[culture]
	var w:=d.x*.5
	var z:=d.z*.5
	# Recessed stone edging and a pair of flanking iron-bound timber rails.
	for side:float in [-1.,1.]:
		for i in 6:
			var q:=Vector3(side*(w-.075),.085,(i-2.5)*z*.31)
			solid(q,Vector3(.19,.17,z*.296),stone.lightened(.045*(i%3)))
		for j in 3:
			var stake:=Vector3(side*(w-.07),.27,z*(.19+j*.29))
			solid(stake,Vector3(.095,.54,.095),oak)
			solid(stake+Vector3.UP*.19,Vector3(.109,.048,.109),Color("#41382e"))
		solid(Vector3(side*(w-.07),.35,z*.48),Vector3(.069,.085,z*.67),oak.lightened(.11))
	# Carved entry frame, stone threshold and hanging lanterns.
	var span:=clampf(w*.34,.39,.91)
	var h:=clampf(d.y*.39,.82,1.9)
	var trim:=Color("#ce9f64") if culture=="river" else oak
	for step in range(3):
		solid(Vector3(0,.036+step*.067,z+.19-step*.09),Vector3(span*2.35-step*.07,.074,.2),stone.lightened(step*.08))
	for side in [-1,1]:
		var post:=Vector3(side*span,0,z+.015)
		solid(post+Vector3.UP*h*.5,Vector3(.104,h,.12),trim)
		for y in [.18,h-.09]:solid(post+Vector3.UP*y,Vector3(.16,.103,.17),roof)
		solid(post+Vector3(0,h*.73,.11),Vector3(.114,.162,.11),Color("#ffce6d"))
		for y in [-.09,.09]:solid(post+Vector3(0,h*.73+y,.11),Vector3(.14,.032,.14),brass)
	solid(Vector3(0,h,z+.02),Vector3(span*2+.28,.14,.18),trim)
	for i in range(9):
		solid(Vector3((i-4)*span*.255,h+.105,z+.025),Vector3(span*.26,.08,.28),roof.lightened(.045*(i%3)))
	if kind in ["hq","wood","forester","sawmill","bakery","brewery","farm","guardhut","mill","butcher","fish"]:
		porch(span,h,z)
	match kind:
		"hq":
			if culture=="alpine":
				solid(Vector3(0,d.y*.66,0),Vector3(.82,d.y*.41,.82),oak)
				cap(Vector3(0,d.y*.855,0))
				for side:float in [-1.,1.]:
					gate_tower(Vector3(side*(w-.61),0,z-.95),d.y*(.81 if side<0 else .67))
				for side in [-1,1]:
					solid(Vector3(side*1.38,.32,z-.06),Vector3(.86,.43,.42),oak)
					for i in range(6):
						solid(Vector3(side*1.38+.12*i-.3,.59+.07*sin(i*2.),z-.06),Vector3(.16,.18,.2),Color("#a13628") if i%2 else Color("#dc9033"))
			elif culture=="river":
				for i in range(4):
					solid(Vector3(0,d.y-.14+i*.18,0),Vector3(2.42-i*.4,.21,2.1-i*.34),brass if i%2 else roof)
				pyramid(Vector3(0,d.y+.48,0),.64,.67,roof)
				for side in [-1,1]:
					var anchor:=Vector3(side*1.58,0,z-.2)
					solid(anchor+Vector3.UP*1.13,Vector3(.38,2.26,.38),Color("#bd8946"))
					for y in [.24,1.98,2.22]:solid(anchor+Vector3.UP*y,Vector3(.48,.13,.48),roof)
					pyramid(anchor+Vector3.UP*2.28,.24,.35,brass)
			else:
				for side in [-1,1]:
					var anchor:=Vector3(side*(w-.61),0,z-.62)
					solid(anchor+Vector3.UP*1.86,Vector3(1.1,3.72,1.1),stone)
					for level in [1.32,2.54,3.62]:
						solid(anchor+Vector3.UP*level,Vector3(1.18,.13,1.18),oak)
						solid(anchor+Vector3(0,level-.42,.56),Vector3(.13,.4,.06),Color("#251d17"))
					pyramid(anchor+Vector3.UP*3.73,.78,1.34,roof)
			standard(Vector3(-w+.16,.12,z-.16))
		"tower","guardhut","fortress","scouttower":
			standard(Vector3(0,d.y-.35,0))
			for i in range(7):
				var x:float=(i-3)*w*.27
				if absf(x)<.46:continue
				solid(Vector3(x,.39,z-.11),Vector3(.23,.78,.23),oak)
				pyramid(Vector3(x,.78,z-.11),.116,.21,Color("#af7949"))
		"wood","sawmill","forester":
			for row in range(3):
				for i in range(4-row):
					var q:=Vector3(-w+.94,.17+.25*row,z-.16-.28*i-.14*row)
					solid(q,Vector3(.28,1.78,.28),oak,Vector3(0,0,PI*.5),true)
					solid(q+Vector3.RIGHT*.895,Vector3(.23,.026,.23),Color("#d49c59"),Vector3(0,0,PI*.5),true)
		"farm":
			for i in range(7):
				for j in range(12):
					var p:=Vector3(w-.11-i*.132,.22,z-.1-j*.158)
					solid(p,Vector3(.057,.44+.12*sin(i+j),.065),Color("#ac7825"))
					solid(p+Vector3.UP*(.24+.06*sin(i+j)),Vector3(.1,.17,.094),Color("#e9b847"))
			for i in range(4):
				solid(Vector3(w-1.08,.29,z-.09-i*.59),Vector3(.091,.58,.091),oak)
			solid(Vector3(w-1.08,.4,z-.96),Vector3(.073,.092,1.94),oak)
		"brewery","bakery","mill","butcher","fish","saltMine","pig","oxstable":
			barrels(Vector3(-w+.36,.055,z-.2))
			for side in [-1,1]:
				solid(Vector3(w-.81+side*.62,.58,z-.14),Vector3(.074,1.16,.074),oak)
			for i in range(7):
				solid(Vector3(w-1.44+i*.21,1.23,z-.45),Vector3(.21,.052,.96),cloth if i%2 else Color("#e3c28a"),Vector3(.22,0,0))

func decorate(model:Node3D,kind:String,culture:String,bounds:AABB):
	var key:=culture+"/"+kind
	if not cache.has(key):
		st=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		compose(kind,culture,bounds.size)
		st.index()
		var mesh:=st.commit()
		if mesh.get_surface_count()==0:
			cache[key]=null
		else:
			var mat:=StandardMaterial3D.new()
			mat.vertex_color_use_as_albedo=true
			mat.vertex_color_is_srgb=true
			mat.roughness=.84
			mat.cull_mode=BaseMaterial3D.CULL_DISABLED
			mesh.surface_set_material(0,mat)
			cache[key]=mesh
	if cache[key]==null:return
	var part:=MeshInstance3D.new()
	part.name="ArchitecturalDetails"
	part.position=bounds.get_center()-Vector3.UP*bounds.size.y*.5
	part.mesh=cache[key]
	model.add_child(part)

func gate_tower(base:Vector3,height:float):
	var slate:=Color("#35623e")
	solid(base+Vector3.UP*height*.5,Vector3(.89,height,.89),Color("#c39162"))
	for i in 4:
		var rot:=Basis(Vector3.UP,i*PI*.5)
		var turn:=Vector3(0,i*PI*.5,0)
		solid(base+rot*Vector3(.43,height*.5,.43),Vector3(.11,height,.11),oak)
		for level in [height-.57,height-1.6]:
			solid(base+rot*Vector3(0,level,.458),Vector3(.42,.54,.04),Color("#31201c"),turn)
			for side:float in [-1.,1.]:
				solid(base+rot*Vector3(side*.091,level,.484),Vector3(.126,.4,.026),Color("#ffbc57"),turn)
			solid(base+rot*Vector3(0,level-.29,.48),Vector3(.62,.085,.16),oak,turn)
	for y in [.2,height-1.05,height]:
		solid(base+Vector3.UP*y,Vector3(1.05,.14,1.05),oak)
	for j in 4:
		pyramid(base+Vector3.UP*(height+.06+j*.24),.74-j*.135,1.12-j*.21,slate.lightened(j*.055))
	solid(base+Vector3.UP*(height+1.29),Vector3(.08,.47,.08),brass)
	pyramid(base+Vector3.UP*(height+1.49),.092,.17,brass)

func porch(span:float,h:float,z:float):
	for side:float in [-1.,1.]:
		solid(Vector3(side*(span-.14),h-.23,z+.09),Vector3(.075,.52,.11),oak,Vector3(0,0,-side*.73))
		solid(Vector3(side*span,h*.73,z+.18),Vector3(.028,.155,.026),brass)
	for i in 12:
		var x:float=(i-5.5)*(span+.22)/6.
		for row in 3:
			solid(Vector3(x,h+.31-row*.062,z-.15+row*.16),Vector3((span+.22)/6.1,.063,.21),roof.lightened(.045*((i+row)%4)),Vector3(.35,0,0))
