extends SubViewportContainer

var scene:=Node3D.new()
var rng:=RandomNumberGenerator.new()
var wood:=Color("#633c24")
var game
var tree_parts:Dictionary={}

func beam(a:Vector3,b:Vector3,w:float,c:Color):
	var piece=game.box(scene,(a+b)*.5,Vector3(w,w,a.distance_to(b)+.03),c)
	piece.look_at(b)

func height_at(x:float)->float:
	return .72+.56*cos(x*PI/6.)

func tree(p:Vector3,h:float,variant:int):
	var maker=preload("res://nature_mesh.gd").new()
	for leaves in [true,false]:
		var id:=variant*2+int(leaves)
		if not tree_parts.has(id):
			tree_parts[id]=maker.deciduous(variant,leaves) if variant<3 else maker.conifer(variant,leaves)
		var node:=MeshInstance3D.new()
		node.mesh=tree_parts[id]
		node.position=p
		node.scale=Vector3.ONE*h
		node.material_override=game.mat(Color("#68843b") if leaves else Color("#a18162"))
		node.material_override.vertex_color_use_as_albedo=true
		scene.add_child(node)

func setup(owner_game):
	game=owner_game
	rng.seed=4017
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	stretch=true
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var view:=SubViewport.new()
	view.own_world_3d=true
	view.msaa_3d=Viewport.MSAA_2X
	add_child(view)
	view.add_child(scene)
	var camera:=Camera3D.new()
	scene.add_child(camera)
	camera.fov=49
	camera.position=Vector3(1,2.48,7.8)
	camera.look_at(Vector3(2.6,1.35,0))
	var env:=Environment.new()
	env.background_mode=Environment.BG_SKY
	env.sky=Sky.new()
	var sky:=ProceduralSkyMaterial.new()
	sky.sky_top_color=Color("#669fbb")
	sky.sky_horizon_color=Color("#dae7ed")
	env.sky.sky_material=sky
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("#f2e7d4")
	env.ambient_light_energy=.47
	env.fog_enabled=true
	env.fog_density=.005
	env.fog_light_color=Color("#c6d5dc")
	camera.environment=env
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-36,-46,0)
	sun.light_energy=1.08
	sun.light_color=Color("#ffe0ae")
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=36
	scene.add_child(sun)
	var water=game.box(scene,Vector3(0,-.12,0),Vector3(65,.24,72),Color.WHITE)
	var shader:=ShaderMaterial.new()
	shader.shader=preload("res://river_lobby.gdshader")
	water.material_override=shader
	var rock:=SphereMesh.new()
	rock.radial_segments=9
	rock.rings=5
	for side in [-1,1]:
		game.box(scene,Vector3(side*10,-.44,-4),Vector3(14.3,2,40),Color("#738248"))
		for i in range(90):
			var stone:=MeshInstance3D.new()
			stone.mesh=rock
			stone.material_override=game.mat(Color("#544f46").lightened(rng.randf()*.12))
			stone.position=Vector3(side*rng.randf_range(2.78,3.35),.14,rng.randf_range(-18,10))
			stone.scale=Vector3(.9,rng.randf_range(.55,1.25),1.4)
			stone.rotation.y=rng.randf()*PI
			scene.add_child(stone)
		for i in range(28):
			tree(Vector3(side*rng.randf_range(3.2,12.),.5,rng.randf_range(-17.,-5.)),rng.randf_range(1.3,4.),i%5)
		for i in range(20):
			var x:float=side*rng.randf_range(2.25,2.8)
			var z:=rng.randf_range(1.1,6.)
			beam(Vector3(x,0,z),Vector3(x+rng.randf_range(-.27,.27),rng.randf_range(.35,.91),z+.14),.036,Color("#5b702a"))
	game.box(scene,Vector3(0,-.4,-12),Vector3(15,2,9),Color("#889555"))
	for i in range(5):
		var id:String=["tower","farm","hq","mill","fortress"][i]
		game.m8_buildings.instantiate(game,scene,{"id":-5-i,"type":id,"rot":0},game.sim,Vector3(-5+i*2.7,.57,-8.7-(i%2)*2),Vector3(3.1,1.,3.1))
	for i in range(31):
		var x:=i*.22-3.3
		var board=game.box(scene,Vector3(x,height_at(x),0),Vector3(.215,.15,1.58),wood.lightened(rng.randf()*.13))
		board.rotation.z=-.29*sin(x*PI/6.)
	for side in [-1,1]:
		for i in range(9):
			var x:=i*.8-3.2
			var y:=height_at(x)
			var z:float=side*.73
			game.box(scene,Vector3(x,y+.22,z),Vector3(.126,1.06,.126),wood)
			game.box(scene,Vector3(x,y+.74,z),Vector3(.16,.095,.16),Color("#ba8543"))
			if i==8:continue
			for offset in [-.15,.28,.62]:
				beam(Vector3(x,y+offset,z),Vector3(x+.8,height_at(x+.8)+offset,z),.17 if offset<0 else .085,wood)
	tree(Vector3(-3.55,.47,1.8),3.7,1)
	tree(Vector3(3.9,.5,2.6),3.2,2)
