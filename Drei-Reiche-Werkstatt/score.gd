extends AudioStreamPlayer
const Pack=preload("res://werkstatt.gd")
var enabled:=true
var menu
func setup(m):
	menu=m
	if DisplayServer.get_name()=="headless":return
	var wav:=AudioStreamWAV.new()
	var rate:=22050
	var beat:=11025
	var notes:=[62,69,74,76,77,76,74,69,58,65,70,72,74,72,69,65,60,67,72,74,76,74,72,67,57,64,69,72,71,69,64,61]
	# Answer the opening phrase with a descending line and a quiet reprise.
	notes.append_array([65,72,76,77,81,79,77,72,60,67,72,76,74,72,67,64,58,65,69,72,74,69,67,65,57,64,69,73,76,73,69,64])
	notes.append_array([62,65,69,74,72,69,65,62,55,62,67,70,69,67,62,58,60,64,67,72,76,72,67,64,57,64,69,73,76,74,73,69])
	var bytes:=PackedByteArray()
	bytes.resize(beat*notes.size()*2)
	# A contrasting modal passage and a low cadence before the reprise.
	notes.append_array([55,62,65,69,67,65,62,60,58,65,67,70,72,70,67,65,60,64,69,74,72,69,65,64,57,62,65,69,67,64,61,57])
	bytes.resize(beat*notes.size()*2)
	notes.append_array([62,65,69,72,74,69,65,64,58,62,65,69,72,70,69,65,55,62,67,69,70,67,65,62,57,61,64,67,69,64,61,57])
	bytes.resize(beat*notes.size()*2)
	for i in range(notes.size()):
		var f:=440.*pow(2.,(notes[i]-69)/12.)
		var bass:=220.*pow(2.,(notes[i-i%8]-69)/12.)
		for j in range(beat):
			var t:=float(j)/rate
			var u:=float(i%8)*.5+t
			var a:=TAU*f*t
			var v:float=(sin(a)+.21*sin(2.*a)+.09*sin(3.*a))*minf(1.,t*70.)*exp(-6.*t)*minf(1.,(.5-t)*60.)
			v+=.35*(sin(TAU*bass*u)+.36*sin(3.*PI*bass*u))*sin(PI*u/4.)
			if i>=32:
				var envelope:=sin(PI*t*2.)
				v+=.2*envelope*sin(a*.5+.07*sin(31.*t))
				if i>=64:v=.71*v+.22*sin(PI*u/4.)*sin(TAU*bass*u*2.)
			if i>=96:v=.74*v+.17*sin(a*1.5)*sin(PI*t*2.)+.09*sin(TAU*bass*u*.5)
			if i>=128:v=.68*v+.24*sin(a*.5)*sin(PI*t*2.)+.12*sin(TAU*bass*u)*sin(PI*u/4.)
			bytes.encode_s16((i*beat+j)*2,int(v*12000))
	wav.format=AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate=rate
	wav.loop_mode=AudioStreamWAV.LOOP_FORWARD
	wav.loop_end=beat*notes.size()
	wav.data=bytes
	var custom=Pack.asset("audio/music")
	if custom:
		custom.loop_mode=AudioStreamWAV.LOOP_FORWARD
		custom.loop_end=roundi(custom.get_length()*custom.mix_rate)
	stream=custom if custom else wav
	volume_db=-17.
	if AudioServer.get_time_since_last_mix()<.5:play()
func enable(on:bool):
	enabled=on
	stream_paused=not on
func _process(dt):
	if enabled and stream!=null and not playing and AudioServer.get_time_since_last_mix()<.5:play()
	if menu.game.get("sim")!=null:
		var tune:float={"alpine":1.,"highland":.89,"river":1.122}.get(menu.game.sim.culture,1.)
		pitch_scale=move_toward(pitch_scale,1. if menu.open_flag else tune,dt*.12)
	var level:float=-15. if menu.open_flag else -23.
	if not menu.open_flag and menu.game.sim!=null:
		if not menu.game.sim.battles.is_empty() or not menu.game.rival_controller.battles.is_empty():level=-29.
	volume_db=move_toward(volume_db,level,dt*5.)
