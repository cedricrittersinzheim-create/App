extends RefCounted
const D=preload("res://delivery.gd")
const NAMES={"wood":"Baumstaemme","boards":"Bretter","grain":"Getreide","water":"Wasser","clay":"Lehm","brick":"Ziegel","stone":"Stein","granite":"Granit","coal":"Kohle","iron":"Eisenerz","gold":"Golderz","gemstone":"Edelsteine","salt":"Salz","tools":"Werkzeug","bars":"Eisenbarren","coins":"Muenzen","beer":"Bier","whisky":"Schnaps","pig_live":"Schwein","meat":"Fleisch","milk":"Milch","cheese":"Kaese","sheep":"Schaf","wool":"Wolle","ox":"Ochse","hide":"Tierhaut","leather":"Leder","flour":"Mehl","fish":"Fisch","bread":"Brot","pretzel":"Brezel","shield":"Schild","weapons":"Schwert","kilt":"Stoff","cloth":"Stoff","preserved":"Poekelfleisch","bow":"Bogen","crossbow":"Armbrust","sapling":"Setzling","goat":"Ziege","ham":"Schinken","wild":"Wildbret","helmet":"Helm","spear":"Speer","vegetables":"Gemuese","sausage":"Wurst","goldbar":"Goldbarren"}
static var textures:Dictionary={}
static var meshes:Dictionary={}
static var shared_mat:StandardMaterial3D=null

static func _ware_material()->StandardMaterial3D:
	if shared_mat==null:
		shared_mat=StandardMaterial3D.new()
		shared_mat.vertex_color_use_as_albedo=true
		shared_mat.vertex_color_is_srgb=true
		shared_mat.roughness=0.78
		shared_mat.metallic=0.06
		shared_mat.diffuse_mode=BaseMaterial3D.DIFFUSE_BURLEY
	return shared_mat

static func _add_box(st:SurfaceTool,c:Vector3,s:Vector3,col:Color,rot_y:float=0.0):
	var h:=s*0.5
	var b:=Basis(Vector3.UP,rot_y)
	var faces:=[
		[Vector3(-h.x,-h.y, h.z),Vector3( h.x,-h.y, h.z),Vector3( h.x, h.y, h.z),Vector3(-h.x, h.y, h.z),Vector3(0,0,1)],
		[Vector3( h.x,-h.y,-h.z),Vector3(-h.x,-h.y,-h.z),Vector3(-h.x, h.y,-h.z),Vector3( h.x, h.y,-h.z),Vector3(0,0,-1)],
		[Vector3( h.x,-h.y, h.z),Vector3( h.x,-h.y,-h.z),Vector3( h.x, h.y,-h.z),Vector3( h.x, h.y, h.z),Vector3(1,0,0)],
		[Vector3(-h.x,-h.y,-h.z),Vector3(-h.x,-h.y, h.z),Vector3(-h.x, h.y, h.z),Vector3(-h.x, h.y,-h.z),Vector3(-1,0,0)],
		[Vector3(-h.x, h.y, h.z),Vector3( h.x, h.y, h.z),Vector3( h.x, h.y,-h.z),Vector3(-h.x, h.y,-h.z),Vector3(0,1,0)],
		[Vector3(-h.x,-h.y,-h.z),Vector3( h.x,-h.y,-h.z),Vector3( h.x,-h.y, h.z),Vector3(-h.x,-h.y, h.z),Vector3(0,-1,0)],
	]
	for f in faces:
		var n:Vector3=(b*f[4]).normalized()
		st.set_normal(n)
		st.set_color(col)
		for idx in [0,1,2,0,2,3]:
			st.add_vertex(c+b*f[idx])

static func _add_cyl(st:SurfaceTool,a:Vector3,b_pt:Vector3,ra:float,rb:float,sides:int,col:Color):
	var d:Vector3=(b_pt-a).normalized()
	var ref:=Vector3.UP if absf(d.dot(Vector3.UP))<0.95 else Vector3.RIGHT
	var u:=d.cross(ref).normalized()
	var v:=d.cross(u).normalized()
	for i in range(sides):
		var a0:=TAU*float(i)/sides
		var a1:=TAU*float(i+1)/sides
		var q0:=u*cos(a0)+v*sin(a0)
		var q1:=u*cos(a1)+v*sin(a1)
		var p0:=a+q0*ra; var p1:=b_pt+q0*rb; var p2:=b_pt+q1*rb; var p3:=a+q1*ra
		st.set_color(col)
		for item in [[p0,q0],[p1,q0],[p2,q1],[p0,q0],[p2,q1],[p3,q1]]:
			st.set_normal(item[1]);st.add_vertex(item[0])
		# End caps
		st.set_normal(-d);st.add_vertex(a);st.add_vertex(p3);st.add_vertex(p0)
		st.set_normal(d);st.add_vertex(b_pt);st.add_vertex(p1);st.add_vertex(p2)

static func _add_sack(st:SurfaceTool,col:Color,tie_col:Color):
	_add_cyl(st,Vector3(0,-0.32,0),Vector3(0,0.08,0),0.28,0.34,10,col)
	_add_cyl(st,Vector3(0,0.08,0),Vector3(0,0.28,0),0.34,0.14,10,col.darkened(0.06))
	_add_cyl(st,Vector3(0,0.24,0),Vector3(0,0.31,0),0.15,0.15,8,tie_col)
	_add_cyl(st,Vector3(0,0.31,0),Vector3(0,0.40,0),0.13,0.20,8,col.lightened(0.06))

static func _add_barrel(st:SurfaceTool,wood:Color,hoop:Color):
	_add_cyl(st,Vector3(0,-0.36,0),Vector3(0,-0.12,0),0.26,0.33,10,wood)
	_add_cyl(st,Vector3(0,-0.12,0),Vector3(0,0.12,0),0.33,0.33,10,wood.lightened(0.04))
	_add_cyl(st,Vector3(0,0.12,0),Vector3(0,0.36,0),0.33,0.26,10,wood)
	for y in [-0.22,0.22]:
		_add_cyl(st,Vector3(0,y-0.03,0),Vector3(0,y+0.03,0),0.325,0.325,10,hoop)

static func _add_crate_with_chunks(st:SurfaceTool,chunk_col:Color,crate_col:Color=Color("#7d5b3a")):
	_add_box(st,Vector3(0,-0.12,0),Vector3(0.68,0.36,0.52),crate_col)
	_add_box(st,Vector3(0,-0.12,0),Vector3(0.72,0.08,0.56),crate_col.darkened(0.18))
	for off in [Vector3(-0.16,0.12,-0.08),Vector3(0.14,0.14,0.06),Vector3(0.0,0.18,-0.02),Vector3(-0.08,0.10,0.12)]:
		_add_box(st,off,Vector3(0.22,0.18,0.20),chunk_col.lightened(off.x*0.3),off.x*3.0)

static func _build_procedural(key:String)->Mesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	match key:
		"wood":
			var bark:=Color("#5c4028")
			var cut:=Color("#c7a270")
			for pos in [Vector3(-0.14,-0.10,0),Vector3(0.14,-0.10,0),Vector3(0.0,0.12,0)]:
				_add_cyl(st,pos+Vector3(0,0,-0.45),pos+Vector3(0,0,0.45),0.13,0.12,8,bark)
				_add_cyl(st,pos+Vector3(0,0,0.44),pos+Vector3(0,0,0.47),0.11,0.11,8,cut)
				_add_cyl(st,pos+Vector3(0,0,-0.47),pos+Vector3(0,0,-0.44),0.11,0.11,8,cut)
		"boards":
			var pine:=Color("#c59a63")
			for row in range(3):
				for col_i in range(2):
					_add_box(st,Vector3((col_i-0.5)*0.26,-0.16+row*0.14,0),Vector3(0.23,0.10,0.88),pine.darkened(row*0.05))
			_add_box(st,Vector3(0,0.0,0.24),Vector3(0.56,0.44,0.05),Color("#4d3826"))
			_add_box(st,Vector3(0,0.0,-0.24),Vector3(0.56,0.44,0.05),Color("#4d3826"))
		"stone","granite":
			var sc:Color=Color("#8c8b84") if key=="stone" else Color("#6e7278")
			_add_box(st,Vector3(-0.12,-0.10,0.04),Vector3(0.42,0.30,0.38),sc,0.15)
			_add_box(st,Vector3(0.16,-0.08,-0.06),Vector3(0.36,0.28,0.36),sc.darkened(0.09),-0.22)
			_add_box(st,Vector3(0.0,0.14,0.0),Vector3(0.34,0.22,0.32),sc.lightened(0.07),0.35)
		"brick":
			var br:=Color("#a64d33")
			for y in range(3):
				for x in range(2):
					_add_box(st,Vector3((x-0.5)*0.30,-0.16+y*0.16,0),Vector3(0.26,0.13,0.46),br.darkened((x+y)*0.04))
		"clay":
			_add_crate_with_chunks(st,Color("#9f6743"))
		"grain":
			_add_sack(st,Color("#c5a976"),Color("#705535"))
		"flour":
			_add_sack(st,Color("#e4dcc8"),Color("#8d7352"))
		"salt":
			_add_sack(st,Color("#d8dde0"),Color("#6d7176"))
		"water":
			_add_barrel(st,Color("#7a5838"),Color("#494c50"))
		"beer":
			_add_barrel(st,Color("#6e4425"),Color("#3f4246"))
		"whisky":
			_add_barrel(st,Color("#5c361e"),Color("#9e7d3c"))
		"milk":
			_add_cyl(st,Vector3(0,-0.32,0),Vector3(0,0.18,0),0.26,0.22,10,Color("#b8b4aa"))
			_add_cyl(st,Vector3(0,0.18,0),Vector3(0,0.32,0),0.14,0.16,8,Color("#d2cec4"))
		"coal":
			_add_crate_with_chunks(st,Color("#26282c"))
		"iron":
			_add_crate_with_chunks(st,Color("#68645e"))
		"gold":
			_add_crate_with_chunks(st,Color("#d6aa3b"))
		"gemstone":
			_add_crate_with_chunks(st,Color("#3b8ea5"))
		"bars","goldbar":
			var mc:Color=Color("#9da4aa") if key=="bars" else Color("#ddb03e")
			for i in range(3):
				_add_box(st,Vector3((i-1)*0.22,-0.10,0),Vector3(0.18,0.14,0.58),mc.darkened(i*0.04))
			_add_box(st,Vector3(0,0.06,0),Vector3(0.20,0.14,0.56),mc.lightened(0.08))
		"coins":
			_add_box(st,Vector3(0,-0.08,0),Vector3(0.56,0.32,0.40),Color("#5a3b22"))
			_add_box(st,Vector3(0,0.10,0),Vector3(0.50,0.10,0.34),Color("#e3ba44"))
		"bread","pretzel":
			var lc:Color=Color("#b97c3b") if key=="bread" else Color("#9f6028")
			_add_box(st,Vector3(0,-0.14,0),Vector3(0.64,0.24,0.48),Color("#8b6742"))
			_add_cyl(st,Vector3(-0.24,0.06,0),Vector3(0.24,0.06,0),0.15,0.15,8,lc)
		"cheese":
			_add_cyl(st,Vector3(0,-0.14,0),Vector3(0,0.16,0),0.34,0.34,12,Color("#dfc15c"))
		"meat","ham","wild","sausage","preserved":
			_add_crate_with_chunks(st,Color("#943c32"))
		"fish":
			_add_crate_with_chunks(st,Color("#668b9c"))
		"vegetables":
			_add_crate_with_chunks(st,Color("#5c8a3c"))
		"wool","cloth","kilt":
			var tc:Color=Color("#ddd6c8") if key=="wool" else (Color("#485b86") if key=="kilt" else Color("#a88f68"))
			_add_cyl(st,Vector3(-0.36,-0.06,-0.12),Vector3(0.36,-0.06,-0.12),0.15,0.15,10,tc)
			_add_cyl(st,Vector3(-0.36,-0.06,0.12),Vector3(0.36,-0.06,0.12),0.15,0.15,10,tc.darkened(0.08))
			_add_cyl(st,Vector3(-0.36,0.14,0.0),Vector3(0.36,0.14,0.0),0.15,0.15,10,tc.lightened(0.06))
		"hide","leather":
			var hc:Color=Color("#8c6a4a") if key=="hide" else Color("#6e472b")
			for i in range(3):
				_add_box(st,Vector3(0,-0.12+i*0.12,0),Vector3(0.62,0.09,0.46),hc.darkened(i*0.05),i*0.08)
		"tools","weapons","spear","bow","crossbow":
			_add_box(st,Vector3(0,-0.10,0),Vector3(0.66,0.22,0.42),Color("#6b4c30"))
			_add_box(st,Vector3(0,0.08,0),Vector3(0.76,0.08,0.10),Color("#9ea4aa"),0.25)
			_add_box(st,Vector3(0.18,0.10,0),Vector3(0.16,0.14,0.22),Color("#787f85"))
		"shield","helmet":
			_add_cyl(st,Vector3(0,-0.16,0),Vector3(0,0.16,0),0.32,0.26,10,Color("#8b9198"))
			_add_cyl(st,Vector3(0,0.14,0),Vector3(0,0.20,0),0.10,0.06,8,Color("#c9a552"))
		"sapling":
			_add_cyl(st,Vector3(0,-0.28,0),Vector3(0,0.0,0),0.20,0.24,8,Color("#6b4e34"))
			_add_cyl(st,Vector3(0,0.0,0),Vector3(0,0.38,0),0.04,0.02,6,Color("#5c4328"))
			_add_cyl(st,Vector3(0,0.12,0),Vector3(0,0.44,0),0.24,0.04,7,Color("#477035"))
		_:
			# pig_live, sheep, goat, ox or unknown: slatted wooden transport crate
			_add_box(st,Vector3(0,0.0,0),Vector3(0.64,0.46,0.48),Color("#87633f"))
			_add_box(st,Vector3(0,0.0,0),Vector3(0.68,0.10,0.52),Color("#5f442a"))
	st.index()
	var m:=st.commit()
	m.surface_set_material(0,_ware_material())
	return m

static func icon(key:String,pixels:int=128)->Texture2D:
	if not NAMES.has(key):return null
	var path:="Drei_Reiche/waren/bilder_%d/%s.png"%[pixels,NAMES[key]]
	if not textures.has(path):
		D.start()
		if D.data.is_empty():return null
		var img:=Image.new()
		if img.load_png_from_buffer(D.zip.read_file(path))!=OK:return null
		img.generate_mipmaps()
		textures[path]=ImageTexture.create_from_image(img)
	return textures[path]

static func mesh(key:String)->Mesh:
	if not NAMES.has(key):return null
	var name_id:String=NAMES[key]
	if not meshes.has(name_id):
		var loaded:Mesh=null
		D.start()
		if not D.data.is_empty():
			var bytes:=D.zip.read_file("Drei_Reiche/waren/glb/"+name_id+".glb")
			if bytes.size()>0:
				var scene=D.Pack.read_model(bytes)
				if scene!=null:
					var model=scene.instantiate()
					var found:Array=model.find_children("*","MeshInstance3D",true,false)
					if found.size()>0:loaded=found[0].mesh
					model.free()
		meshes[name_id]=loaded if loaded!=null else _build_procedural(key)
	return meshes[name_id]

static func pose(shape:Mesh,center:Vector3,width:float)->Transform3D:
	var bounds:=shape.get_aabb()
	var factor:=width/maxf(.001,bounds.size[bounds.size.max_axis_index()])
	return Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*factor),center-bounds.get_center()*factor)

static func show_item(parent:Node3D,key:String,center:Vector3,width:float)->MeshInstance3D:
	var shape:=mesh(key)
	if not shape:return null
	var part:=MeshInstance3D.new()
	part.mesh=shape
	part.transform=pose(shape,center,width)
	part.set_meta("ware",key)
	parent.add_child(part)
	return part

static func carry(person:Node3D,key:String):
	if person.get_meta("current_ware","")==key:return
	person.set_meta("current_ware",key)
	var old=person.get_node_or_null("Traglast")
	if old:
		person.remove_child(old)
		old.queue_free()
	if key!="":
		var width:=.22 if "human" in person and person.human!=null else .28
		var piece:=show_item(person,key,Vector3(0,.52,.22),width)
		if piece:piece.name="Traglast"
		if "cargo" in person and person.cargo!=null:person.cargo.visible=false
		if "human" in person and person.human!=null:
			person.last_loaded=true
			person.update_carried_position()

static func sign(game,parent:Node3D,base:Vector3,key:String):
	var post:=Node3D.new()
	post.name="Fund_"+key
	post.position=base
	parent.add_child(post)
	game.box(post,Vector3(0,.18,0),Vector3(.028,.36,.028),Color("#633c24"))
	var texture:=icon(key,512)
	if texture==null:return
	for i in 3:
		var panel:=Sprite3D.new()
		panel.position.y=.38
		panel.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		panel.render_priority=i
		panel.shaded=false
		panel.pixel_size=[.32,.28,.26][i]/512.
		if i<2:
			if not textures.has("plain"):
				var img:=Image.create(1,1,false,Image.FORMAT_RGBA8)
				img.fill(Color.WHITE)
				textures.plain=ImageTexture.create_from_image(img)
			panel.texture=textures.plain
			panel.pixel_size*=512.
			panel.modulate=Color("#533019") if i==0 else Color("#ffda91")
		else:panel.texture=texture
		post.add_child(panel)
