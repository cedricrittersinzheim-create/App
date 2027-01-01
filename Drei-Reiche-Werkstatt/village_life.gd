extends Node3D
var g
var flock:Array=[]
var chimneys:Dictionary={}
var clock:=0.
var delay:=0.
func setup(game):
	g=game
	for i in 5:
		var bird=Node3D.new()
		add_child(bird)
		var wings:Array=[]
		for side in [-1,1]:
			var pivot=Node3D.new()
			bird.add_child(pivot)
			g.box(pivot,Vector3(.095*side,0,0),Vector3(.19,.016,.073),Color("#eadfc9"))
			g.box(pivot,Vector3(.205*side,0,-.025),Vector3(.066,.016,.045),Color("#43454a"))
			wings.append(pivot)
		g.box(bird,Vector3.ZERO,Vector3(.066,.061,.215),Color("#fff6e3"))
		g.box(bird,Vector3(0,0,.13),Vector3(.026,.023,.06),Color("#ce8a37"))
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
	emitter.scale_amount_min=.10
	emitter.scale_amount_max=.23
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
	ramp.colors=PackedColorArray([Color(1,1,1,.48),Color(1,1,1,0)])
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
		var t=clock*.24+i*.056
		var radius=6.+abs(i-2)*.44
		pair[0].position=center+Vector3(radius*cos(t),3.7+.24*sin(t*4+i),radius*sin(t))
		pair[0].rotation.y=-t
		pair[0].rotation.z=-.22
		var flap=.16+.55*sin(clock*9.+i)*smoothstep(.2,.8,sin(clock*.9+i))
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
