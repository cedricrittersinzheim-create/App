@tool
extends EditorScenePostImport

# Applied by the editor importer; exported scenes reference committed shared textures.
static var cache:Dictionary={}
static var definitions:Dictionary={}

func linear_to_srgb_color(a:Array)->Color:
	return Color(float(a[0]),float(a[1]),float(a[2]),float(a[3]) if a.size()>3 else 1.0).linear_to_srgb()

func texture(info:Dictionary)->Texture2D:
	var path:String="res://assets_m8/shared/"+str(info["file"])
	if not ResourceLoader.exists(path):
		push_error("Gemeinsame Gebäudetextur fehlt: "+path)
		return null
	return load(path) as Texture2D

func shared_material(name:String)->StandardMaterial3D:
	if cache.has(name):return cache[name]
	if definitions.is_empty():
		var f=FileAccess.open("res://assets_m8/shared/materials.json",FileAccess.READ)
		if f==null:
			push_error("Gemeinsame Gebäudematerialien fehlen")
			return null
		definitions=JSON.parse_string(f.get_as_text())
	if not definitions.has(name):return null
	var d:Dictionary=definitions[name]
	var p:Dictionary=d.get("pbrMetallicRoughness",{})
	var m:=StandardMaterial3D.new()
	m.resource_name=name
	m.albedo_color=linear_to_srgb_color(p.get("baseColorFactor",[1,1,1,1]))
	m.metallic=float(p.get("metallicFactor",1.0))
	m.roughness=float(p.get("roughnessFactor",1.0))
	m.cull_mode=BaseMaterial3D.CULL_DISABLED if d.get("doubleSided",false) else BaseMaterial3D.CULL_BACK
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if p.has("baseColorTexture"):
		m.albedo_texture=texture(p["baseColorTexture"])
	if p.has("metallicRoughnessTexture"):
		var mr=texture(p["metallicRoughnessTexture"])
		m.roughness_texture=mr
		m.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		if m.metallic>0.0:
			m.metallic_texture=mr
			m.metallic_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	if d.has("normalTexture"):
		m.normal_enabled=true
		m.normal_texture=texture(d["normalTexture"])
		m.normal_scale=float(d["normalTexture"].get("scale",1.0))
	for info in [p.get("baseColorTexture",{}),d.get("normalTexture",{})]:
		var tr=info.get("extensions",{}).get("KHR_texture_transform",{})
		if not tr.is_empty():
			m.uv1_scale=Vector3(float(tr.get("scale",[1,1])[0]),float(tr.get("scale",[1,1])[1]),1)
			m.uv1_offset=Vector3(float(tr.get("offset",[0,0])[0]),float(tr.get("offset",[0,0])[1]),0)
			break
	if d.has("emissiveFactor"):
		var e=linear_to_srgb_color(d["emissiveFactor"])
		var strength=float(d.get("extensions",{}).get("KHR_materials_emissive_strength",{}).get("emissiveStrength",1.0))
		m.emission_enabled=true
		m.emission=e
		m.emission_energy_multiplier=strength
	cache[name]=m
	return m

func _post_import(scene:Node)->Object:
	var nodes:Array=[scene]
	nodes.append_array(scene.find_children("*","MeshInstance3D",true,false))
	for n in nodes:
		if n is MeshInstance3D and n.mesh!=null:
			for i in n.mesh.get_surface_count():
				var old:Material=n.mesh.surface_get_material(i)
				if old!=null and old.resource_name.begins_with("PR_"):
					var replacement=shared_material(old.resource_name)
					if replacement!=null:
						n.mesh.surface_set_material(i,replacement)
					else:
						push_error("Unbekanntes Gebäudematerial: "+old.resource_name)
	return scene
