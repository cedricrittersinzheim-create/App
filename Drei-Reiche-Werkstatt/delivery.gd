extends RefCounted
const Pack=preload("res://werkstatt.gd")
static var zip:ZIPReader
static var data:Dictionary={}
static var scenes:Dictionary={}
static var failures:Array=[]
static func start():
	if zip!=null:return
	zip=ZIPReader.new()
	if zip.open("res://lieferung.zip")==OK:
		data=JSON.parse_string(FileAccess.get_file_as_string("res://lieferung.json"))

static func fetch(c:String,k:String,role:bool=false,lod:int=0,stage:int=0):
	start()
	if not data.has(c):return null
	var section:Dictionary=data[c]
	var folder:String=section.root
	if role:folder+="Figuren/"
	var name_id:String=(section.roles if role else section.buildings).get(k,"")
	if name_id=="":return null
	if stage>0:
		folder+="Bauphasen/"
		name_id+="_1_Baustelle" if stage==1 else "_2_Rohbau"
	elif lod>0:folder+="LOD%d/"%lod
	var path:=folder+name_id+".glb"
	if not scenes.has(path):
		scenes[path]=Pack.read_model(zip.read_file(path))
		if scenes[path]==null:failures.append(path)
	return scenes[path]

static func play(model:Node3D,clip:String="")->AnimationPlayer:
	var player:=model.find_child("*AnimationPlayer*",true,false) as AnimationPlayer
	if player==null:return null
	if clip=="" and player.get_animation_list().size():clip=player.get_animation_list()[0]
	if player.has_animation(clip):
		player.get_animation(clip).loop_mode=Animation.LOOP_LINEAR
		player.play(clip)
	return player
