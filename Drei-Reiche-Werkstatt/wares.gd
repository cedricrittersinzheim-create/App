extends RefCounted
const D=preload("res://delivery.gd")
const NAMES={"wood":"Baumstaemme","boards":"Bretter","grain":"Getreide","water":"Wasser","clay":"Lehm","brick":"Ziegel","stone":"Stein","granite":"Granit","coal":"Kohle","iron":"Eisenerz","gold":"Golderz","gemstone":"Edelsteine","salt":"Salz","tools":"Werkzeug","bars":"Eisenbarren","coins":"Muenzen","beer":"Bier","whisky":"Schnaps","pig_live":"Schwein","meat":"Fleisch","milk":"Milch","cheese":"Kaese","sheep":"Schaf","wool":"Wolle","ox":"Ochse","hide":"Tierhaut","leather":"Leder","flour":"Mehl","fish":"Fisch","bread":"Brot","pretzel":"Brezel","shield":"Schild","weapons":"Schwert","kilt":"Stoff","cloth":"Stoff","preserved":"Poekelfleisch","bow":"Bogen","crossbow":"Armbrust","sapling":"Setzling","goat":"Ziege","ham":"Schinken","wild":"Wildbret","helmet":"Helm","spear":"Speer","vegetables":"Gemuese","sausage":"Wurst","goldbar":"Goldbarren"}
static var textures:Dictionary={}
static var meshes:Dictionary={}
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
		D.start()
		if D.data.is_empty():return null
		var scene=D.Pack.read_model(D.zip.read_file("Drei_Reiche/waren/glb/"+name_id+".glb"))
		if scene==null:return null
		var model=scene.instantiate()
		meshes[name_id]=model.find_children("*","MeshInstance3D",true,false)[0].mesh
		model.free()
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
		var piece:=show_item(person,key,Vector3(0,.29,.15),.21)
		if piece:piece.name="Traglast"

static func sign(game,parent:Node3D,base:Vector3,key:String):
	var post:=Node3D.new()
	post.name="Fund_"+key
	post.position=base
	parent.add_child(post)
	game.box(post,Vector3(0,.32,0),Vector3(.06,.64,.06),Color("#633c24"))
	var texture:=icon(key,512)
	if texture==null:return
	for i in 3:
		var panel:=Sprite3D.new()
		panel.position.y=.66
		panel.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		panel.render_priority=i
		panel.shaded=false
		panel.pixel_size=[.55,.49,.46][i]/512.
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
