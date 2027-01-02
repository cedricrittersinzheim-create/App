extends Node3D
var g
var flock:Array=[]
var chimneys:Dictionary={}
var clock:=0.
var delay:=0.

func _make_wing_mesh(side:float)->ArrayMesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var inner:=Color("#ddd4c4")
	var mid:=Color("#bfb5a4")
	var tip:=Color("#383a3e")
	var p0:=Vector3(0.0,0.0,0.03)
	var p1:=Vector3(0.0,0.0,-0.035)
	var m0:=Vector3(side*0.065,0.012,0.025)
	var m1:=Vector3(side*0.065,0.008,-0.030)
	var t0:=Vector3(side*0.135,-0.008,-0.010)
	var t1:=Vector3(side*0.125,-0.010,-0.042)
	var quads:=[[p0,p1,m1,m0,inner],[m0,m1,t1,t0,mid]]
	for q in quads:
		var n:Vector3=Vector3.UP
		st.set_normal(n);st.set_color(q[4])
		for idx in [0,1,2,0,2,3]: st.add_vertex(q[idx])
	st.set_normal(Vector3.UP);st.set_color(tip)
	st.add_vertex(t0);st.add_vertex(t1);st.add_vertex(Vector3(side*0.165,-0.015,-0.034))
	st.index()
	var m:=st.commit()
	var mat:=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.vertex_color_is_srgb=true
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.roughness=0.82
	m.surface_set_material(0,mat)
	return m

func _make_body_mesh()->ArrayMesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nose:=Vector3(0,0.004,0.085)
	var tail_l:=Vector3(-0.028,0.002,-0.085)
	var tail_r:=Vector3(0.028,0.002,-0.085)
	var top:=Vector3(0,0.018,0.01)
	var bot:=Vector3(0,-0.014,0.01)
	var lft:=Vector3(-0.020,0.0,0.01)
	var rgt:=Vector3(0.020,0.0,0.01)
	var back:=Vector3(0,0.002,-0.045)
	var tris:=[
		[nose,top,rgt,Color("#e6dfd0")],[nose,lft,top,Color("#e6dfd0")],
		[nose,rgt,bot,Color("#c9c0b0")],[nose,bot,lft,Color("#c9c0b0")],
		[top,back,rgt,Color("#d5ccb9")],[top,lft,back,Color("#d5ccb9")],
		[bot,rgt,back,Color("#b7ae9c")],[bot,back,lft,Color("#b7ae9c")],
		[back,tail_l,tail_r,Color("#484a4f")],
	]
	for t in tris:
		var n:Vector3=(t[2]-t[0]).cross(t[1]-t[0]).normalized()
		st.set_normal(n);st.set_color(t[3])
		st.add_vertex(t[0]);st.add_vertex(t[1]);st.add_vertex(t[2])
	st.index()
	var m:=st.commit()
	var mat:=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.vertex_color_is_srgb=true
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.roughness=0.80
	m.surface_set_material(0,mat)
	return m

func setup(game):
	g=game
	var body_m:=_make_body_mesh()
	var wl_m:=_make_wing_mesh(-1.0)
	var wr_m:=_make_wing_mesh(1.0)
	for i in 5:
		var bird:=Node3D.new()
		add_child(bird)
		var bm:=MeshInstance3D.new();bm.mesh=body_m;bm.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;bird.add_child(bm)
		var wings:Array=[]
		for side in [-1,1]:
			var pivot:=Node3D.new()
			bird.add_child(pivot)
			var wm:=MeshInstance3D.new();wm.mesh=wl_m if side<0 else wr_m;wm.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;pivot.add_child(wm)
			wings.append(pivot)
		flock.append([bird,wings])

func plume(b):
	var emitter=CPUParticles3D.new()
	add_child(emitter)
	emitter.amount=9
	emitter.local_coords=false
	emitter.lifetime=2.8
	emitter.gravity=Vector3.UP*.15
	emitter.initial_velocity_min=.18
	emitter.initial_velocity_max=.34
	emitter.scale_amount_min=.07
	emitter.scale_amount_max=.18
	emitter.spread=11.
	var shape=SphereMesh.new()
	shape.radial_segments=8
	shape.rings=4
	var mat=StandardMaterial3D.new()
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo=true
	mat.albedo_color=Color("#b8ac9f")
	shape.material=mat
	emitter.mesh=shape
	var ramp=Gradient.new()
	ramp.colors=PackedColorArray([Color(1,1,1,.42),Color(1,1,1,0)])
	emitter.color_ramp=ramp
	emitter.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var origin=Vector3.ZERO
	var cells=g.sim.building_cells(b)
	for p in cells:origin+=g.position_of(p)
	emitter.position=origin/cells.size()+Vector3.UP*.92
	return emitter

func _process(dt):
	if g==null or g.sim.tiles.is_empty() or g.menu_m7.is_open():return
	visible=g.weather.effects and g.zoom<36. and g.landscape.density>0
	if not visible:return
	clock+=dt*minf(1.5,g.current_speed)
	var center=g.position_of(g.sim.start)
	for i in flock.size():
		var pair=flock[i]
		var t=clock*.22+i*.085
		var radius=6.8+abs(i-2)*.55
		pair[0].position=center+Vector3(radius*cos(t),4.8+.28*sin(t*3.5+i),radius*sin(t))
		pair[0].rotation.y=-t
		pair[0].rotation.z=-.18
		var flap=.10+.48*sin(clock*8.5+i)*smoothstep(.2,.8,sin(clock*.85+i))
		pair[1][0].rotation.z=-flap
		pair[1][1].rotation.z=flap
	delay-=dt
	if delay>0:return
	delay=.65
	for id in chimneys.keys():
		if not g.sim.buildings.has(id):
			chimneys[id].queue_free()
			chimneys.erase(id)
	for b in g.sim.buildings.values():
		if b.type not in ["house","bakery","smelter","smith","brickworks","armory"] or not b.done:continue
		if not chimneys.has(b.id):chimneys[b.id]=plume(b)
		var e=chimneys[b.id]
		e.emitting=(b.type=="house" or b.get("working",false)) and not b.get("paused",false)
		e.direction=Vector3(g.weather.wind_dir.x*g.weather.strength,1.,g.weather.wind_dir.y*g.weather.strength)
