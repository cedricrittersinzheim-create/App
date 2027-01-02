extends Node3D
# Visual-only weather clock. All weather components use one state and time base.
const PRESETS=[{"cloud":.16,"rain":0.0,"wind":.32},{"cloud":.77,"rain":0.0,"wind":.62},{"cloud":.97,"rain":.82,"wind":1.0}]
const LABELS=["Sonnig","Bewölkt","Regen"]
var mode:int=0
var strength:float=.32
var cloud:float=.16
var rain:float=0.
var elapsed:float=0.
var hour:float=9.5
var wind_dir:=Vector2(.86,.51).normalized()
var effects:=true
var day_locked:=false
var environment:Environment
var sun:DirectionalLight3D
var sky_mat:ShaderMaterial
var particles:CPUParticles3D
var light_color:Color
var light_energy:float
var ambient:Color
var ambient_energy:float
var sun_rotation:Vector3
var wetness:float=0.
var daylight:float
var twilight:float
var fog_density:float
var direct_sun:float

func setup(env:Environment,directional:DirectionalLight3D):
	environment=env
	var advanced:=RenderingServer.get_current_rendering_method()=="forward_plus"
	environment.glow_enabled=true
	environment.glow_intensity=.46
	environment.glow_strength=.88
	environment.glow_bloom=.07
	environment.glow_hdr_threshold=1.05
	environment.glow_hdr_scale=1.8
	environment.ambient_light_source=Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_sky_contribution=0.65
	if advanced:
		environment.ssr_enabled=true
		environment.ssr_max_steps=48
		environment.ssr_depth_tolerance=.22
		environment.sdfgi_enabled=true
		environment.sdfgi_min_cell_size=.9
		environment.sdfgi_cascades=4
		environment.sdfgi_energy=.65
		environment.ssao_enabled=true
		environment.ssao_radius=.56
		environment.ssao_intensity=1.05
		environment.ssil_enabled=true
		environment.ssil_radius=1.7
		environment.ssil_intensity=.7
	sun=directional
	sky_mat=ShaderMaterial.new()
	sky_mat.shader=preload("res://sky.gdshader")
	sky_mat.set_shader_parameter("volume",advanced)
	var sky:=Sky.new()
	sky.sky_material=sky_mat
	sky.radiance_size=Sky.RADIANCE_SIZE_256
	sky.process_mode=Sky.PROCESS_MODE_REALTIME
	environment.sky=sky
	environment.background_mode=Environment.BG_SKY
	particles=CPUParticles3D.new()
	particles.amount=980 if advanced else 680
	particles.lifetime=1.25
	particles.emission_shape=CPUParticles3D.EMISSION_SHAPE_BOX
	particles.emission_box_extents=Vector3(15,3,15)
	particles.direction=Vector3(.1,-1,.06)
	particles.spread=0
	particles.gravity=Vector3(0,-7,0)
	particles.initial_velocity_min=13
	particles.initial_velocity_max=18
	particles.local_coords=false
	particles.emitting=false
	var droplet:=BoxMesh.new()
	droplet.size=Vector3(.011,.45,.011)
	var drop_mat:=StandardMaterial3D.new()
	drop_mat.albedo_color=Color(.76,.84,.91,.36)
	drop_mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	drop_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	droplet.material=drop_mat
	particles.mesh=droplet
	particles.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.particle_flag_align_y=true
	add_child(particles)
	update(0.,Vector3.ZERO)

func set_mode(i:int):
	mode=posmod(i,PRESETS.size())

func jump_hour():
	hour=fposmod(hour+3.,24.)

func update(dt:float,focus:Vector3):
	elapsed+=dt
	if not day_locked:hour=fposmod(hour+dt*24./480.,24.)
	var target:Dictionary=PRESETS[mode]
	var a:=1.-exp(-dt*1.5)
	strength=lerpf(strength,target.wind,a)
	cloud=lerpf(cloud,target.cloud,a)
	rain=lerpf(rain,target.rain,a)
	# A physical-ish sun arc: dawn and dusk remain warm, true night has no direct sunlight.
	var elevation:=sin((hour-6.)/12.*PI)
	daylight=smoothstep(-.07,.42,elevation)
	twilight=exp(-pow(elevation/.24,2.))
	direct_sun=maxf(0.,elevation)
	wetness=lerpf(wetness,rain,1.-exp(-dt*(.20 if rain>wetness else .04)))
	var warm:=twilight
	sun_rotation=Vector3(-maxf(2.,asin(clampf(elevation,-1.,1.))*180./PI*.72),-125.+hour*10.,0.)
	var day_color:=Color("#fff0cf").lerp(Color("#ffad63"),twilight*.92)
	light_color=day_color.lerp(Color("#d8e4ed"),cloud*.70)
	light_energy=maxf(.18,pow(direct_sun,.6)*1.14*(1.-cloud*.73))
	ambient=Color("#8fa4cc").lerp(Color("#d2e3e7"),daylight).lerp(Color("#a6bac5"),rain*.55)
	ambient=ambient.lerp(Color("#caa8a6"),twilight*.19)
	ambient_energy=lerpf(.46,.68,daylight)+cloud*.14*daylight
	# Orthographic camera sits 170 world units away: keep aerial haze subtle.
	fog_density=lerpf(.00017,.00065,cloud)+rain*.0011
	sun.rotation_degrees=sun_rotation
	sun.light_color=light_color
	sun.light_energy=light_energy
	sun.shadow_blur=1.55+cloud*1.25
	sun.shadow_enabled=direct_sun>.02
	environment.ambient_light_color=ambient
	environment.ambient_light_energy=ambient_energy
	environment.fog_enabled=true
	environment.fog_density=fog_density*(.55+.17*rain)
	environment.fog_light_color=Color("#5a729e").lerp(Color("#c5dae0"),daylight).lerp(Color("#a4b8c2"),rain*.7)
	environment.fog_light_energy=.75
	environment.fog_sky_affect=.25
	sky_mat.set_shader_parameter("cloudiness",cloud)
	sky_mat.set_shader_parameter("weather_time",elapsed if effects else 0.)
	sky_mat.set_shader_parameter("wind_dir",wind_dir)
	sky_mat.set_shader_parameter("wind_strength",strength if effects else 0.)
	sky_mat.set_shader_parameter("daylight",daylight)
	sky_mat.set_shader_parameter("warmth",warm)
	sky_mat.set_shader_parameter("sun_direction",sun.transform.basis.z)
	particles.position=focus+Vector3(0,14,0)
	particles.direction=Vector3(wind_dir.x*strength*.31,-1.,wind_dir.y*strength*.31).normalized()
	particles.emitting=effects and rain>.25

func apply_material(m:ShaderMaterial):
	if m==null:return
	m.set_shader_parameter("weather_time",elapsed if effects else 0.)
	m.set_shader_parameter("wind_dir",wind_dir)
	m.set_shader_parameter("wind_strength",strength if effects else 0.)
	m.set_shader_parameter("cloudiness",cloud)
	m.set_shader_parameter("rain",rain)
	if m.shader.resource_path.ends_with("ground.gdshader") or m.shader.resource_path.ends_with("water.gdshader"):m.set_shader_parameter("wetness",wetness)

func snapshot()->Dictionary:
	return {"mode":LABELS[mode],"hour":hour,"elapsed":elapsed,"wind":[wind_dir.x,wind_dir.y],"strength":strength,"cloud":cloud,"rain":rain,"sun_energy":light_energy,"sun_color":light_color.to_html(false),"ambient":ambient.to_html(false),"ambient_energy":ambient_energy,"sun_rotation":[sun_rotation.x,sun_rotation.y,sun_rotation.z],"wetness":wetness,"fog_density":fog_density,"daylight":daylight,"twilight":twilight,"direct_sun":direct_sun}

var snowfall:=false
func winter_mode(active:bool):
	if snowfall==active:return
	snowfall=active
	var shape:=particles.mesh as BoxMesh
	shape.size=Vector3(.044,.045,.044) if active else Vector3(.011,.45,.011)
	shape.material.albedo_color=Color(.92,.97,1.,.86) if active else Color(.76,.84,.91,.36)
	particles.gravity=Vector3.DOWN*(.55 if active else 7.)
	particles.lifetime=5.8 if active else 1.25
	particles.initial_velocity_min=1.6 if active else 13.
	particles.initial_velocity_max=2.7 if active else 18.
	particles.spread=15. if active else 0.
	particles.restart()
