extends SceneTree
const Overlay=preload("res://build_overlay.gd")
const Sim=preload("res://simulation.gd")
const Hex=preload("res://hex_grid.gd")
class Fixture extends Node3D:
	var sim
	var camera:Camera3D
	var selection="farm"
	var rotation_index=0
	var road_path:Array=[]
	var last_hover=Vector2i(-200,-200)
	var focus=Vector3.ZERO
	var zoom=34.
	var yaw=.66
	var landscape
	func position_of(p:Vector2i)->Vector3:
		var w:=Hex.world(p)
		return Vector3(w.x,sim.tiles[p].height,w.y)
	func normal(_x:float,_z:float)->Vector3:return Vector3.UP
	func sample(x:float,z:float)->float:
		var p:=Hex.cell(Vector2(x,z))
		return float(sim.tiles[p].height) if sim.tiles.has(p) else 0.
	# Minimal fixture adapter for the one-edge witness tested below. Real arbitrary
	# route preview is separately exercised through main.tscn by test_m7_road.gd.
	func road_preview_to(p:Vector2i)->Array:
		if road_path.is_empty() or road_path.has(p) or not sim.tiles.has(p):return []
		var a:Vector2i=road_path.back()
		var t:Dictionary=sim.tiles[p]
		if Hex.distance(a,p)!=1 or not sim.owned(p) or not t.seen or t.water or t.trees>0 or t.ore!="" or sim.occupied.has(p) or sim.road_cells.has(p):return []
		if absf(float(t.height)-float(sim.tiles[a].height))>float(sim.build_rules.road.max_slope):return []
		return [a,p]
	func _ready():
		sim=Sim.new()
		sim.setup("alpine",101,64)
		landscape=self
		var c:=Hex.world(sim.start)
		focus=Vector3(c.x,0,c.y)
		camera=Camera3D.new()
		camera.projection=Camera3D.PROJECTION_ORTHOGONAL
		camera.size=zoom
		add_child(camera);camera.make_current()
		camera.position=focus+Vector3(10,25,10)
		camera.look_at(focus)

func _initialize():call_deferred("run")
func run():
	var fixture:=Fixture.new()
	root.add_child(fixture)
	await process_frame
	var o=Overlay.new();fixture.add_child(o);o.setup(fixture)
	o.update()
	assert(o.visible and o.visible_markers.size()>0)
	var total:=0
	for p in o.visible_markers:
		var m:Dictionary=o.visible_markers[p]
		assert(fixture.sim.owned(p) and fixture.sim.tiles[p].seen)
		assert(fixture.sim.flag_reason(p)=="" if m.type=="flag" else fixture.sim.placement(m.type,p,0)=="")
		# Independently verify highest legal class at the anchor for ordinary plots.
		var highest:=""
		for kind in ["mine","large","medium","small"]:
			for type in fixture.sim.catalogue:
				if type=="hq" or not fixture.sim.catalogue[type].enabled:continue
				if fixture.sim.build_class(type)==kind and fixture.sim.placement(type,p,0)=="":
					highest=kind
					break
			if highest!="":break
		if highest=="":highest="flag"
		assert(m["class"]==highest)
		total+=1
	print("PASS overlay legal exact class and all visible witnesses: ",total)
	fixture.selection="inspect"
	o.update();assert(not o.visible and not o.tooltip.visible)
	fixture.selection="road"
	fixture.road_path=[fixture.sim.hq_flag]
	o.update()
	assert(o.visible and "0 Kanten" in o.road_tooltip())
	for d in Hex.DIRS:
		var p:Vector2i=fixture.sim.hq_flag+d
		if o.valid_next(p):
			fixture.last_hover=p
			break
	assert(o.valid_next(fixture.last_hover))
	o.update()
	assert(o.preview_mesh.visible and "1 Kanten" in o.road_tooltip())
	fixture.road_path.append(fixture.last_hover)
	fixture.last_hover=Vector2i(-999,-999)
	o.update()
	var speed:float=fixture.sim.transport_speed({"paved":false,"animal_id":0})
	assert("%.1f s"% (1./speed) in o.road_tooltip())
	assert(o.preview_mesh.visible and o.preview_mesh.material_override.shader==preload("res://road.gdshader"))
	print("PASS road preview genuine next edge and real dirt-carrier speed: ",o.road_tooltip())
	fixture.selection="flag"
	fixture.rotation_index=1
	o.update()
	assert(o.visible)
	fixture.sim.revision+=1
	o.update()
	for p in o.visible_markers:
		var m:Dictionary=o.visible_markers[p]
		assert(fixture.sim.flag_reason(p)=="" if m.type=="flag" else fixture.sim.placement(m.type,p,1)=="")
	print("PASS mode/rotation/revision refresh and hidden on inspect")
	# Three cultures and a newly discovered mine. Fresh catalogue cache on culture switch.
	for culture in ["alpine","highland","river"]:
		fixture.sim.setup(culture,707,64)
		fixture.selection="farm"
		fixture.rotation_index=2
		for p in fixture.sim.tiles:
			if fixture.sim.tiles[p].ore!="" and fixture.sim.tiles[p].seen:fixture.sim.tiles[p].known=true
		var t:=Time.get_ticks_msec()
		o.update()
		var count:int=o.visible_markers.size()
		assert(count>0 and count<=o.MAX_MARKERS)
		for p in o.visible_markers:
			var m:Dictionary=o.visible_markers[p]
			assert(fixture.sim.flag_reason(p)=="" if m.type=="flag" else fixture.sim.placement(m.type,p,2)=="")
		print("PASS ",culture," rotation 2, ",count," markers; refresh+verify ",Time.get_ticks_msec()-t," ms")
	print("PASS build_overlay")
	quit()
