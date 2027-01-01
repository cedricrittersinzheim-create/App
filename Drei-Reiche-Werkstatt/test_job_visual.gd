extends SceneTree
# Focused read-only renderer fixture (not evidence of economic state progression).
const Sim=preload("res://simulation.gd")
const JobVisual=preload("res://job_visual.gd")
func _initialize():call_deferred("run")
func run():
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.set_process(false)
	var s=Sim.new()
	s.setup("alpine",2026,64)
	var entrance:Vector2i=s.hq_flag
	var path:Array=[entrance,entrance+Vector2i(1,0),entrance+Vector2i(2,0)]
	var b:Dictionary={"id":2,"type":"wood","done":true,"flag":entrance,"profession_tool":true,
		"job":{"phase":"outbound","target":path.back(),"path":path.duplicate(),"distance":.5,"progress":0.0,"cargo":{}}}
	s.buildings[2]=b
	var view=JobVisual.new()
	for p in game.sim.tiles:game.sim.tiles[p].seen=false
	view.setup(game,s,true)
	assert(view.actors.size()==1)
	assert(not view.actors[2].actor.visible)
	view.reveal_preview=true;view.animate(.05)
	var entry:Dictionary=view.actors[2];var actor=entry.actor
	assert(actor.visible and not entry.payload.visible and entry.tool.visible)
	var start:Vector3=actor.position
	b.job.distance=1.5
	for i in range(10):view.animate(.05)
	assert(actor.position.distance_to(start)>.8)
	assert(absf(actor.position.x-game.position_of(path[1]).lerp(game.position_of(path[2]),.5).x)<.03)
	b.job.phase="work";b.job.distance=2.;b.job.progress=.18
	view.animate(.05)
	assert(not entry.payload.visible and absf(actor.arms[1].rotation.x)>0.1)
	b.job.phase="return";b.job.path.reverse();b.job.distance=.5;b.job.cargo={"wood":2}
	var saved:Dictionary=b.job.duplicate(true)
	for i in range(10):view.animate(.05)
	assert(entry.payload.visible and entry.payload.get_meta("units")==2 and not entry.tool.visible)
	assert(entry.payload.get_meta("actual_cargo")=={"wood":2})
	assert(b.job==saved)
	assert(not actor.cargo.visible)
	assert(not view.collect_dynamic_actor_meshes().is_empty())
	b.job.cargo={}
	view.animate(.05)
	assert(not entry.payload.visible and entry.tool.visible)
	for role in ["quarry","forester"]:
		b.type=role
		view.rebuild()
		assert(view.actors[2].tool.get_child_count()>=3)
		b.job.phase="work";b.job.progress=.21
		view.animate(.05)
		assert(view.actors[2].actor.visible)
	view.reveal_preview=false;view.animate(.05)
	assert(not view.actors[2].actor.visible)
	b.profession_tool=false;view.animate(.05)
	assert(view.actors.is_empty())
	print("M7_JOB_VISUAL_PASS three roles, real path interpolation, tool swings, exact return cargo, fog and removal; fixture state unchanged")
	quit()
