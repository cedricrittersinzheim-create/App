extends RefCounted
static func attach(parent:Node3D,center:Vector3):
	var fire:=GPUParticles3D.new()
	fire.name="Brand"
	fire.position=center+Vector3.UP*.38
	fire.amount=42
	fire.lifetime=1.2
	fire.preprocess=1.1
	var proc:=ParticleProcessMaterial.new()
	proc.direction=Vector3.UP
	proc.spread=18.
	proc.initial_velocity_min=.6
	proc.initial_velocity_max=1.1
	proc.gravity=Vector3(.1,.25,0)
	proc.emission_shape=ParticleProcessMaterial.EMISSION_SHAPE_BOX
	proc.emission_box_extents=Vector3(.29,.12,.29)
	var ramp:=GradientTexture1D.new()
	var colors:=Gradient.new()
	colors.offsets=PackedFloat32Array([0.,.26,.55,.72,1.])
	colors.colors=PackedColorArray([Color("#fff19b"),Color("#ff8c17"),Color("#c23314"),Color("#462e28a8"),Color("#372e2800")])
	ramp.gradient=colors
	proc.color_ramp=ramp
	fire.process_material=proc
	var mesh:=SphereMesh.new()
	mesh.radius=.115
	mesh.height=.33
	mesh.radial_segments=7
	mesh.rings=4
	var mat:=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material=mat
	fire.draw_pass_1=mesh
	fire.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(fire)
