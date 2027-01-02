extends SceneTree
const Worker=preload("res://worker.gd")
const SFX=preload("res://spatial_sfx.gd")
const JobVisual=preload("res://job_visual.gd")
const Sim=preload("res://simulation.gd")
func _initialize():call_deferred("run")
func run():
	var group:=Node3D.new();root.add_child(group)
	var before:=Time.get_ticks_msec()
	for i in range(1000):
		var actor=Worker.new();group.add_child(actor)
		actor.setup(["alpine","highland","river"][i%3],Color("#a77c51"))
		actor.set_lod(0)
		actor.position=Vector3(i%50,0,floori(i/50.))
		assert(actor.human!=null and actor.human.lod==2)
		for entry in actor.human.meshes:
			if entry.node.visible:assert(entry.lod==2)
	var elapsed:=Time.get_ticks_msec()-before
	print("M8_WORKER_1000_FAR_SETUP_MS ",elapsed," (headless; not GPU FPS)")
	var a=group.get_child(0)
	a.set_lod(1)
	assert(a.human.lod==0)
	assert(a.human.model.find_child("Body_LOD0",true,false).visible)
	assert(a.human.skeleton.get_bone_count()>=20)
	a.animate(Vector3(0,0,1),Vector3.FORWARD,.1,1.,true)
	assert(a.cargo.visible and a.player.current_animation=="carry")
	a.animate(Vector3(0,0,1),Vector3.FORWARD,.1,0.,false)
	assert(not a.cargo.visible and a.player.current_animation=="idle")
	a.set_lod(0)
	assert(a.human.lod==2)
	assert(not a.human.model.find_child("Body_LOD0",true,false).visible)
	print("M8_LOD_PASS 1000 workers far, dynamic high/low meshes, articulated gait and cargo")
	group.queue_free();await process_frame
	var game=load("res://main.tscn").instantiate();root.add_child(game);await process_frame;game.set_process(false)
	var sfx=game.audio_controller;sfx.reset_world();sfx.tick(.1)
	for name in SFX.SFX_KEYS:
		var stream:AudioStreamWAV=sfx.streams[name]
		assert(stream.data.size()>1000 and stream.mix_rate==SFX.RATE)
		assert(stream.data.decode_s16(0)<=32767)
	assert(sfx.streams.water.loop_mode==AudioStreamWAV.LOOP_FORWARD)
	assert(sfx.streams.wood.loop_mode==AudioStreamWAV.LOOP_DISABLED)
	# Exact real renderer input fixture: work only triggered by progress.
	var s=game.sim
	var target:Vector2i=s.start+Vector2i(1,0)
	var b:Dictionary={"id":123,"type":"wood","done":true,"flag":s.hq_flag,"profession_tool":true,
		"job":{"phase":"work","target":target,"path":[s.hq_flag,target],"distance":1.0,"progress":.15,"cargo":{}}}
	s.buildings[123]=b
	sfx.tick(.1);assert(sfx.event_counts.get("wood",0)==1)
	sfx.tick(.1);assert(sfx.event_counts.get("wood",0)==1)
	b.job.progress=.7;sfx.tick(.1);assert(sfx.event_counts.get("wood",0)==2)
	b.job.phase="return";b.job.progress=1.2;sfx.tick(.1);assert(sfx.event_counts.get("wood",0)==2)
	b.job.phase="work";b.job.progress=.9
	s.tiles[target].seen=false;sfx.tick(.1);assert(sfx.event_counts.get("wood",0)==2)
	s.tiles[target].seen=true
	sfx.set_sfx(false,.65);b.job.progress=1.2;sfx.tick(.1);assert(sfx.event_counts.get("wood",0)==2)
	for player in sfx.voices:assert(not player.playing)
	sfx.set_sfx(true,.5);b.job.progress=1.7;sfx.tick(.1);assert(sfx.event_counts.get("wood",0)==3)
	var far:Vector3=sfx.listener.global_position+Vector3(100.,0.,0.)
	assert(not sfx.play_effect("wood",far))
	game.current_speed=0.;b.job.progress=3.;sfx.tick(.1);assert(sfx.event_counts.get("wood",0)==3)
	s.buildings.erase(123)
	# Weather intensity drives actual ambient level, not a random playlist.
	game.weather.rain=.8;sfx.tick(.1);assert(sfx.loops.rain.playing)
	game.weather.rain=0.;sfx.tick(.1);assert(not sfx.loops.rain.playing)
	sfx.reset_world();assert(sfx.event_counts.is_empty())
	for player in sfx.voices:assert(not player.playing)
	print("M8_SFX_PASS 13 original valid wave streams, real progress/phase gating, fog/distance, pause, volume/mute, weather and reset")
	for kind in SFX.SFX_KEYS:
		assert(sfx.streams[kind].save_to_wav("res://m8_"+kind+".wav")==OK)
	# Export actual model nodes from profession renderer for an offline comparison.
	var meshes:Dictionary={};var records:Array=[]
	var cultures=["alpine","highland","river"];var roles=["wood","quarry","forester"]
	for row in range(roles.size()):
		for col in range(cultures.size()):
			var mock=Sim.new();mock.setup(cultures[col],2026,64)
			var view=JobVisual.new();view.game=game;view.sim=mock;root.add_child(view)
			var entry:Dictionary=view.make_actor({"id":row*3+col,"type":roles[row]})
			var actor=entry.actor
			actor.set_lod(1)
			actor.position=Vector3(col*.75,0,row*1.1);actor.rotation.y=.27
			actor.arms[1].rotation.x=-.5 if row==2 else -1.05
			collect(actor,meshes,records)
			# actor removed only after export to keep independent fixture.
			view.queue_free()
	var file:=FileAccess.open("res://m8_profession_geometry.json",FileAccess.WRITE)
	file.store_string(JSON.stringify({"meshes":meshes,"objects":records}))
	print("M8_MODEL_EXPORT_PASS ",records.size()," visible meshes, ",meshes.size()," shared geometry sources")
	sfx.reset_world()
	game.queue_free();await process_frame;await process_frame
	quit()
func collect(node:Node,meshes:Dictionary,records:Array):
	if node is Node3D and not node.visible:return
	if node is MeshInstance3D and node.mesh!=null:
		var key:=str(node.mesh.get_instance_id())
		if not meshes.has(key):
			var verts:Array=[]
			for p in node.mesh.get_faces():verts.append([p.x,p.y,p.z])
			meshes[key]=verts
		var t:Transform3D=node.global_transform
		var mat=node.get_active_material(0)
		var color:Color=mat.albedo_color if mat is BaseMaterial3D else Color.WHITE
		records.append({"mesh":key,"color":color.to_html(false),"origin":[t.origin.x,t.origin.y,t.origin.z],"basis":[[t.basis.x.x,t.basis.x.y,t.basis.x.z],[t.basis.y.x,t.basis.y.y,t.basis.y.z],[t.basis.z.x,t.basis.z.y,t.basis.z.z]]})
	for child in node.get_children():collect(child,meshes,records)
