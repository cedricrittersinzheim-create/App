extends Node3D
const Pack=preload("res://werkstatt.gd")
# Original procedural foley/ambient effects. No music, melodies, speech, or samples.
# Read-only listener of real job/road/battle/weather state with spatial attenuation.
const Hex=preload("res://hex_grid.gd")
const RATE:=22050
const MAX_VOICES:=16
const RANGE:=22.0
const SFX_KEYS=["wood","quarry","forester","hammer","step","hoof","clink","water","wind","rain","saw","splash","loom"]
var game:Node3D
var listener:AudioListener3D
var streams:Dictionary={}
var voices:Array[AudioStreamPlayer3D]=[]
var loops:Dictionary={}
var marks:Dictionary={}
var event_counts:Dictionary={}
var enabled:=true
var master_volume:=.65
var scan_time:=0.0
var ambient_time:=.6
var water_target:=Vector3.ZERO
var water_present:=false

func setup(parent_game:Node3D):
	game=parent_game
	if get_parent()==null:game.add_child(self)
	name="SpatialSFX"
	if listener!=null:return
	for kind in SFX_KEYS:
		var custom=Pack.asset("audio/"+kind)
		streams[kind]=custom if custom else make_stream(kind)
	listener=AudioListener3D.new();listener.name="TerrainListener";add_child(listener);listener.make_current()
	for i in range(MAX_VOICES):
		var player:=AudioStreamPlayer3D.new()
		player.name="TimedFoley_%d"%i
		player.unit_size=3.0
		player.max_distance=RANGE
		player.attenuation_model=AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		add_child(player);voices.append(player)
	for name in ["water","wind","rain"]:
		var player:=AudioStreamPlayer3D.new();player.name="%s_Ambience"%name
		player.unit_size=6.0 if name=="water" else 14.0
		player.max_distance=RANGE if name=="water" else 100.0
		player.attenuation_model=AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		player.stream=streams[name];add_child(player);loops[name]=player

func set_sfx(on:bool,volume:float):
	enabled=on;master_volume=clampf(volume,0.,1.)
	if not enabled or master_volume<.001:
		for v in voices:v.stop()
		for v in loops.values():v.stop()
	else:
		for v in voices:
			if v.playing:v.volume_db=linear_to_db(maxf(.0001,float(v.get_meta("base",.2))*master_volume))

func settings()->Dictionary:return {"sfx_enabled":enabled,"sfx_volume":master_volume}

func reset_world():
	marks.clear();event_counts.clear()
	scan_time=0.;ambient_time=.6;water_present=false
	for v in voices:v.stop()
	for v in loops.values():v.stop()

func make_stream(kind:String)->AudioStreamWAV:
	var loop:=kind in ["water","wind","rain"]
	var duration:float={"saw":.39,"splash":.42,"loom":.21,"wood":.18,"quarry":.22,"forester":.13,"hammer":.14,"step":.12,"hoof":.12,"clink":.22,"water":2.5,"wind":3.0,"rain":2.5}[kind]
	var count:=int(RATE*duration)
	var rng:=RandomNumberGenerator.new();rng.seed=unsigned_hash(kind)
	var samples:=PackedFloat32Array();samples.resize(count)
	var smooth:=0.0;var slow:=0.0
	for i in range(count):
		var t:=float(i)/RATE
		var n:=rng.randf_range(-1.,1.)
		smooth=lerpf(smooth,n,.10)
		slow=lerpf(slow,n,.012)
		var attack:=minf(1.,t/.003)
		var value:=0.0
		match kind:
			"saw":value=(n-smooth)*.24*sin(PI*t/duration)*(.6+.4*sin(TAU*85.*t))
			"splash":value=(smooth*.36+sin(TAU*(350.+t*710.)*t)*.08)*exp(-6.*t)*attack
			"loom":value=(sin(TAU*261.*t)+n)*.27*exp(-23.*t)*attack
			"wood":value=(n*.24*exp(-t*85.)+smooth*.52*exp(-t*28.)+sin(t*TAU*116.)*.23*exp(-t*42.))*attack
			"quarry":value=(n*.32*exp(-t*115.)+(sin(t*TAU*803.)*.22+sin(t*TAU*1429.)*.15)*exp(-t*27.)+smooth*.23*exp(-t*42.))*attack
			"forester":value=(n-smooth)*.22*exp(-t*33.)*attack+smooth*.19*exp(-t*22.)*attack
			"hammer":value=(n*.25*exp(-t*95.)+smooth*.32*exp(-t*36.)+sin(t*TAU*168.)*.35*exp(-t*50.))*attack
			"step":value=(smooth*.65+(.12*(n-smooth)))*exp(-t*31.)*attack
			"hoof":value=(sin(t*TAU*83.)*.23+smooth*.61+n*.12*exp(-t*90.))*exp(-t*43.)*attack
			"clink":value=(n*.12*exp(-t*90.)+(sin(t*TAU*1371.)*.22+sin(t*TAU*2483.)*.14)*exp(-t*26.))*attack
			"water":value=(n-smooth)*.08+smooth*.38+slow*.32
			"wind":value=slow*.76+smooth*.20
			"rain":value=n*.16+(n-smooth)*.075+smooth*.18
		if not loop:value*=minf(1.,maxf(0.,(duration-t)/.015))
		samples[i]=value
	# Smooth loop seam using short crossfade of endpoints.
	if loop:
		var fade:=int(RATE*.035)
		for i in range(fade):
			var k:=count-fade+i;var blend:=float(i)/float(fade)
			samples[k]=lerpf(samples[k],samples[i],blend*.85)
			samples[i]*=lerpf(.18,1.,blend)
			samples[k]*=lerpf(1.,.18,blend)
	var bytes:=PackedByteArray();bytes.resize(count*2)
	for i in range(count):bytes.encode_s16(i*2,roundi(clampf(samples[i],-1.,1.)*28000.))
	var wave:=AudioStreamWAV.new();wave.format=AudioStreamWAV.FORMAT_16_BITS;wave.mix_rate=RATE;wave.stereo=false;wave.data=bytes
	if loop:wave.loop_mode=AudioStreamWAV.LOOP_FORWARD;wave.loop_begin=0;wave.loop_end=count
	return wave

func unsigned_hash(value:String)->int:return hash("DreiReiche-original-foley-"+value)&0x7fffffff

func exposed(p:Vector2i)->bool:return game.sim.tiles.has(p) and game.sim.tiles[p].seen

func play_effect(kind:String,p:Vector3,volume:float=.36)->bool:
	if AudioServer.get_time_since_last_mix()>=.5:return false
	if not enabled or master_volume<.001 or not streams.has(kind) or listener.global_position.distance_to(p)>RANGE:return false
	if not exposed(Hex.cell(Vector2(p.x,p.z))):return false
	for player in voices:
		if player.playing:continue
		player.global_position=p;player.stream=streams[kind]
		# Small repeatable variations keep overlapping tools from sounding identical.
		player.pitch_scale=1.+.018*float((int(event_counts.get(kind,0))*3+int(absf(p.x)*10))%7-3)
		player.set_meta("base",volume)
		player.volume_db=linear_to_db(maxf(.0001,volume*master_volume))
		player.play()
		event_counts[kind]=int(event_counts.get(kind,0))+1
		return true
	return false

func scan_sim(sim,side:String,active:Dictionary):
	for id in sim.buildings:
		var b:Dictionary=sim.buildings[id]
		var key:=side+"_job_"+str(id)
		var job:Dictionary=b.get("job",{})
		if str(job.get("phase",""))=="work" and job.has("target"):
			active[key]=true
			var progress:float=float(job.get("progress",0.))
			var bucket:=floori(progress*2.4)
			var last:Dictionary=marks.get(key,{})
			# A strike is attached to advancing true work, never to the wall clock.
			if progress>.06 and (last.is_empty() or bucket!=int(last.get("bucket",-1)) or progress<float(last.get("progress",0.))):
				play_effect(str(b.type),game.position_of(job.target)+Vector3(0,.35,0),.55)
			marks[key]={"bucket":bucket,"progress":progress}
		elif b.get("working",false) and b.type in ["sawmill","well","fish","weaver","smith","armory","mint"]:
			active[key]=true
			var stroke:=int(float(b.progress)*1.25)
			if marks.get(key,{}).get("bucket",-1)!=stroke:
				var fx:String={"sawmill":"saw","well":"splash","fish":"splash","weaver":"loom"}.get(b.type,"clink")
				play_effect(fx,game.position_of(b.flag),.3)
			marks[key]={"bucket":stroke}
		elif not b.done and int(b.get("builder",0))>0 and b.get("phase_paid",false):
			active[key]=true
			var progress:float=float(b.get("progress",0.));var bucket:=floori(progress*2.6)
			var last:Dictionary=marks.get(key,{})
			if progress>.06 and (last.is_empty() or bucket!=int(last.get("bucket",-1)) or progress<float(last.get("progress",0.))):
				play_effect("hammer",game.position_of(b.flag)+Vector3(0,.4,0),.43)
			marks[key]={"bucket":bucket,"progress":progress}
	for road in sim.roads:
		if road.path.size()<2 or road.state!="moving":continue
		var key:=side+"_carrier_"+str(road.carrier_id);active[key]=true
		var distance:float=clampf(float(road.t),0.,1.)*(road.path.size()-1)
		var bucket:=floori(distance*2.6)
		var last:Dictionary=marks.get(key,{})
		if not last.is_empty() and (bucket!=int(last.get("bucket",0)) or int(last.get("dir",0))!=int(road.dir)):
			var j:=mini(floori(distance),road.path.size()-2)
			var a:Vector3=game.position_of(road.path[j]);var b:Vector3=game.position_of(road.path[j+1])
			var p:=a.lerp(b,distance-j)
			play_effect("hoof" if int(road.get("animal_id",0))>0 else "step",p+Vector3(0,.12,0),.34)
		marks[key]={"bucket":bucket,"dir":road.dir}
	# Solo battles retain sound at true duel progress.
	for battle in sim.battles:
		if battle.state!="duel" or battle.path.size()<2:continue
		var key:=side+"_duel_"+str(battle.id);active[key]=true
		var progress:float=float(battle.duel);var bucket:=floori(progress*2.)
		if bucket!=int(marks.get(key,{}).get("bucket",-1)):
			play_effect("clink",game.position_of(battle.path.back())+Vector3(0,.35,0),.37)
		marks[key]={"bucket":bucket}

func scan_battles(controller,active:Dictionary):
	for battle in controller.battles:
		if battle.state!="duel" or battle.path.size()<2:continue
		var key:="cross_"+str(battle.id);active[key]=true
		var bucket:=floori(float(battle.duel)*2.)
		if bucket!=int(marks.get(key,{}).get("bucket",-1)):
			play_effect("clink",game.position_of(battle.path.back())+Vector3(0,.35,0),.37)
		marks[key]={"bucket":bucket}

func refresh_water():
	water_present=false
	var closest:=999.0
	var cell:=Hex.cell(Vector2(game.focus.x,game.focus.z))
	for p in Hex.range_cells(cell,14):
		if not exposed(p) or not game.sim.tiles[p].water:continue
		var pos:Vector3=game.position_of(p)
		var distance:=pos.distance_to(listener.global_position)
		if distance<closest:
			closest=distance;water_target=pos+Vector3(0,.2,0);water_present=true

func loop_level(kind:String,p:Vector3,volume:float):
	var player:AudioStreamPlayer3D=loops[kind]
	if not enabled or master_volume<.001 or volume<.003:
		if player.playing:player.stop()
		return
	player.global_position=p;player.volume_db=linear_to_db(maxf(.0001,volume*master_volume))
	if not player.playing and AudioServer.get_time_since_last_mix()<.5:player.play()

func tick(dt:float):
	if game==null or listener==null or game.sim.tiles.is_empty():return
	# Listener is deliberately on terrain in an orthographic game, not at the
	# distant camera. Its orientation matches camera yaw for left/right panorama.
	listener.global_position=game.focus+Vector3(0,clampf(game.zoom*.065,1.35,7.),0)
	listener.rotation.y=game.yaw
	if not enabled or master_volume<.001:return
	scan_time+=dt;ambient_time+=dt
	if scan_time>=.07:
		scan_time=0.
		# Frozen game state generates no new work sound; loops track weather independent.
		if game.current_speed>0:
			var active:Dictionary={}
			scan_sim(game.sim,"human",active)
			var controller=game.get("rival_controller")
			if controller!=null and controller.active and controller.ai!=null:
				scan_sim(controller.ai,"ai",active)
				scan_battles(controller,active)
			for key in marks.keys():
				if not active.has(key):marks.erase(key)
	if ambient_time>=.6:
		ambient_time=0.;refresh_water()
	loop_level("water",water_target,.28 if water_present else 0.)
	var here:=listener.global_position+Vector3(0,0,-1.)
	loop_level("wind",here,.12*clampf(float(game.weather.strength),0.,1.))
	loop_level("rain",here,.23*clampf(float(game.weather.rain),0.,1.))

func shutdown():
	# AudioServer needs playback references released before SceneTree shutdown.
	set_sfx(false,0.)
	for v in voices:
		if is_instance_valid(v):v.stop();v.stream=null
	for v in loops.values():
		if is_instance_valid(v):v.stop();v.stream=null
	streams.clear()
