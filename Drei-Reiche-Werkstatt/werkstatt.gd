extends RefCounted
# Optional, local data only. An absent key always uses the built-in asset.
static var ROOT:="user://Werkstatt/"
static var manifest:Dictionary={}
static var cache:Dictionary={}
static var issues:Array[String]=[]
static var ready:=false

static func start():
	if ready:return
	ready=true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ROOT))
	if not FileAccess.file_exists(ROOT+"paket.json"):return
	var data=JSON.parse_string(FileAccess.get_file_as_string(ROOT+"paket.json"))
	if not data is Dictionary or data.get("format")!=1 or not data.get("assets") is Dictionary:
		issues.append("Ungültiges Paketformat")
		return
	if data.get("active",false)!=true:return
	if str(data.get("source","")).strip_edges().is_empty():
		issues.append("Herkunft fehlt")
		return
	manifest=data

static func asset(key:String):
	start()
	if cache.has(key):return cache[key]
	var item=manifest.get("assets",{}).get(key)
	if item==null:return null
	cache[key]=null
	if not item is String or item.contains("..") or item.get_file()!=item or item.contains(":") or DirAccess.open(ROOT).is_link(item):
		issues.append(key+" · Dateiname ungültig")
		return null
	var file:=ROOT+str(item)
	var handle:=FileAccess.open(file,FileAccess.READ)
	if not handle or handle.get_length()>33554432:
		issues.append(key+" · fehlt oder größer als 32 MiB")
		return null
	var raw:=handle.get_buffer(handle.get_length())
	var value
	var ext:=file.get_extension().to_lower()
	match key.get_slice("/",0):
		"building","carrier":
			if ext=="glb":value=read_model(raw)
		"audio","voice":
			if ext=="wav" and raw.size()>44 and raw.slice(0,4).get_string_from_ascii()=="RIFF":
				value=AudioStreamWAV.load_from_buffer(raw)
		"icon","menu","normal":
			var img:=Image.new()
			if ext=="png" and raw.size()>24 and raw[0]==137 and raw[1]==80 and img.load_png_from_buffer(raw)==OK and maxi(img.get_width(),img.get_height())<=4096:
				img.generate_mipmaps()
				value=ImageTexture.create_from_image(img)
	if value==null:issues.append(key+" · unlesbar oder falsches Format")
	cache[key]=value
	return value

static func read_model(raw:PackedByteArray):
	if raw.size()<24 or raw.decode_u32(0)!=0x46546c67 or raw.decode_u32(4)!=2 or raw.decode_u32(8)!=raw.size():return null
	var end:=20+raw.decode_u32(12)
	if end>raw.size():return null
	var data=JSON.parse_string(raw.slice(20,end).get_string_from_utf8())
	if not data is Dictionary or not data.get("meshes") is Array:return null
	for section in ["buffers","images"]:
		if not data.get(section,[]) is Array:return null
		for part in data.get(section,[]):
			if not part is Dictionary or part.has("uri"):return null
	var doc:=GLTFDocument.new()
	var state:=GLTFState.new()
	if doc.append_from_buffer(raw,"",state)!=OK:return null
	var node:=doc.generate_scene(state)
	if not node is Node3D:
		if node:node.free()
		return null
	var useful:=false
	for part in node.find_children("*","MeshInstance3D",true,false):
		if part.mesh and part.mesh.get_aabb().has_volume():useful=true
	for part in node.find_children("*","Camera3D",true,false)+node.find_children("*","Light3D",true,false):
		part.free()
	var scene:=PackedScene.new()
	var valid:=useful and scene.pack(node)==OK
	node.free()
	return scene if valid else null

static func audit()->String:
	start()
	for key in manifest.get("assets",{}):asset(str(key))
	var count:=0
	for entry in cache.values():
		if entry!=null:count+=1
	return "%s · %d geladen · %d Hinweise"%[manifest.get("name","Standard"),count,issues.size()]
