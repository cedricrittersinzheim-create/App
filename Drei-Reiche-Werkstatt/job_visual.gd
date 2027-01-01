extends Node3D
# A read-only view of the resource worker's actual job; never modifies simulation.
const Hex=preload("res://hex_grid.gd")
const Worker=preload("res://worker.gd")
const ROLES=["wood","quarry","forester"]
const ROLE_COLOR={"wood":Color("#986448"),"quarry":Color("#838a85"),"forester":Color("#507849")}
const FOE=Color("#b84039")
var game:Node3D
var sim
var opponent:=false
var reveal_preview:=false
var actors:Dictionary={}

func setup(parent_game:Node3D,actual_sim,is_opponent:bool=false):
	game=parent_game
	sim=actual_sim
	opponent=is_opponent
	if get_parent()==null:game.add_child(self)
	name="OpponentResourceJobs" if opponent else "PlayerResourceJobs"
	rebuild()

func exposed(p:Vector2i)->bool:
	return reveal_preview or (game.sim.tiles.has(p) and game.sim.tiles[p].seen)

func rebuild():
	if game==null or sim==null:return
	for child in get_children():
		remove_child(child)
		child.queue_free()
	actors.clear()
	animate(0.)

func make_actor(b:Dictionary)->Dictionary:
	var actor=Worker.new()
	add_child(actor)
	actor.name="Job_%s_%s"%[b.type,b.id]
	var culture:String=sim.culture
	var color:Color=ROLE_COLOR.get(b.type,Color("#b87342") if b.type in ["mill","bakery","farm"] else Color("#497b87"))
	if opponent:color=color.lerp(FOE,.62)
	actor.setup(culture,color)
	dress(actor,culture,b.type)
	var tool:=Node3D.new();tool.name="HeldTool"
	actor.arms[1].add_child(tool);tool.position=Vector3(0,-.22,.025)
	tool.rotation.x=.2
	var shaft:=Color("#7f5533");var iron:=Color("#747b82")
	match b.type:
		"wood":
			game.box(tool,Vector3(0,-.11,0),Vector3(.035,.31,.035),shaft)
			game.box(tool,Vector3(0,-.25,0),Vector3(.15,.077,.035),iron)
			game.box(tool,Vector3(.062,-.25,0),Vector3(.032,.09,.019),iron.lightened(.23))
		"quarry":
			game.box(tool,Vector3(0,-.11,0),Vector3(.04,.31,.04),shaft)
			game.box(tool,Vector3(0,-.26,0),Vector3(.215,.04,.034),iron)
			var left=game.box(tool,Vector3(-.106,-.245,0),Vector3(.09,.029,.03),iron)
			left.rotation.z=-.49
			var right=game.box(tool,Vector3(.106,-.275,0),Vector3(.09,.029,.03),iron)
			right.rotation.z=-.49
		"forester":
			game.box(tool,Vector3(0,-.11,0),Vector3(.04,.29,.04),shaft)
			game.box(tool,Vector3(0,-.25,0),Vector3(.095,.12,.028),iron)
			game.box(tool,Vector3(0,-.305,0),Vector3(.085,.028,.022),iron.lightened(.2))
			game.box(tool,Vector3(0,-.012,0),Vector3(.09,.028,.04),shaft)
		_:
			var length:=.65 if b.type in ["fish","farm","hunter"] else .32
			game.box(tool,Vector3(0,-length*.38,0),Vector3(.033,length,.033),shaft)
			if b.type in ["bakery","mill","brewery","well"]:
				game.box(tool,Vector3(0,-.25,0),Vector3(.14,.14,.046),Color("#dfa862"))
			elif b.type!="fish":
				game.box(tool,Vector3(0,-length*.82,0),Vector3(.22,.073,.065),iron)
	# Separate geometry represents actual simulator cargo. Teacher/debug crate from baseline hidden.
	var payload:=Node3D.new();payload.name="ResourceCargo";actor.add_child(payload)
	payload.position=Vector3(0,.27,.15);payload.visible=false
	return {"actor":actor,"tool":tool,"payload":payload,"signature":"","phase":""}

func dress(actor:Node3D,culture:String,role:String):
	actor.set_profession(role)
	if opponent:game.box(actor.torso,Vector3(0,.22,-.101),Vector3(.20,.075,.025),Color("#b84039"))

func update_payload(entry:Dictionary,cargo:Dictionary):
	var signature:=""
	var keys:Array=cargo.keys()
	keys.sort()
	var total:=0
	for res in keys:
		var n:=maxi(0,int(cargo[res]));total+=n
		if n>0:signature+="%s:%d;"%[res,n]
	var payload:Node3D=entry.payload
	if entry.signature!=signature:
		for child in payload.get_children():
			payload.remove_child(child);child.queue_free()
		entry.signature=signature
		var idx:=0
		# A maximum of four visible pieces for legibility; exact amount on metadata.
		for res in keys:
			for n in range(mini(4-idx,maxi(0,int(cargo[res])))):
				var color:Color=game.goods_color(str(res))
				var p:=Vector3((idx%2-.5)*.11,.025+floori(idx/2.)*.065,.025)
				if preload("res://wares.gd").show_item(payload,res,Vector3(0,.08*idx,.025),.24 if res in ["wood","boards"] else .13):
					idx+=1
					continue
				if str(res)=="wood":
					var piece=entry.actor.sculpt(payload,p,Vector3(.10,.085,.20),Color("#9a6942"))
					piece.rotation.x=PI/2
					game.box(payload,p+Vector3(0,.005,.083),Vector3(.07,.068,.025),Color("#d3af7c"))
				elif str(res)=="boards":
					var center:=Vector3(0,.055*idx,.095)
					game.box(payload,center,Vector3(.51,.047,.145),Color("#daa462"))
					game.box(payload,center+Vector3(0,.025,0),Vector3(.49,.006,.12),Color("#f3c683"))
				elif str(res)=="stone":
					var rock=game.box(payload,p,Vector3(.10,.085,.09),Color("#939991"))
					rock.rotation.y=.35*idx;rock.rotation.x=.14
				else:game.box(payload,p,Vector3(.10,.075,.09),color)
				idx+=1
			if idx>=4:break
	payload.set_meta("actual_cargo",cargo.duplicate())
	payload.set_meta("units",total)
	payload.visible=total>0
	entry.tool.visible=total==0

func animate_saw(entry:Dictionary,b:Dictionary,dt:float,subtick:float):
	var actor=entry.actor
	var flag:Vector3=game.position_of(b.flag)
	var center:=Vector3.ZERO
	var cells:Array=sim.building_cells(b)
	for cell in cells:center+=game.position_of(cell)
	center/=cells.size()
	var forward:=Vector3.BACK.rotated(Vector3.UP,-float(b.rot)*PI/3.)
	var door:=center+forward*float(b.size.y)*.37
	var duration:=float(sim.industry.sawmill_walk_seconds)
	var leaving:bool=b.has("saw_return")
	var entering:bool=b.has("saw_entry")
	var cutting:bool=b.get("working",false)
	var inside:bool=not leaving and not entering and (cutting or b.progress>0.)
	if not entry.has("dust"):
		var dust:=MeshInstance3D.new()
		dust.name="Sawdust"
		dust.mesh=QuadMesh.new()
		dust.mesh.size=Vector2(1.35,1.15)
		dust.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat:=ShaderMaterial.new()
		mat.shader=preload("res://sawdust.gdshader")
		dust.material_override=mat
		add_child(dust)
		entry.dust=dust
	entry.dust.visible=cutting
	if cutting:
		entry.dust.position=door+Vector3.UP*.73+forward*.32
		entry.dust.material_override.set_shader_parameter("cutting_time",float(b.progress)+subtick)
	actor.visible=not inside
	entry.phase="sawing" if cutting else ("inside" if inside else ("boards" if leaving else ("enter" if entering else "idle")))
	if inside:return
	var weight:=0.
	if entering:weight=clampf((float(b.saw_entry)+subtick)/duration,0.,1.)
	if leaving:weight=clampf((float(b.saw_return)-subtick)/duration,0.,1.)
	var at:=flag.lerp(door,weight)
	at.y=game.landscape.sample(at.x,at.z)+.053
	var dir:=flag-door if leaving else door-flag
	if leaving and entry.signature=="":actor.initialized=false
	actor.animate(at,dir,dt,game.current_speed if entering or leaving else 0.,leaving)
	actor.cargo.visible=false
	update_payload(entry,{"boards":int(b.pending.get("boards",0))} if leaving else {})

var idle_time:=0.
func animate(dt:float,subtick:float=0.):
	idle_time=fmod(idle_time+dt,TAU*10.)
	if game==null or sim==null:return
	var active:Dictionary={}
	for b in sim.buildings.values()+sim.enemy_posts.values():
		var id=b.get("id",0)
		if b.has("march_path"):
			var march:Array=b.march_path
			var distance:=minf(float(b.march_step)+subtick*float(sim.rules.dirt_speed),march.size()-1)
			var segment:=mini(floori(distance),march.size()-2)
			if exposed(march[segment]):
				var key=-int(id) if b.has("id") else str(b.p)+"_reinforcement"
				active[key]=true
				var origin:Vector3=game.position_of(march[segment])
				var goal:Vector3=game.position_of(march[segment+1])
				var here:=origin.lerp(goal,distance-segment)
				here.y=game.landscape.sample(here.x,here.z)+.053
				if not actors.has(key):actors[key]={"actor":game.make_soldier(self,here,opponent),"phase":"march"}
				actors[key].actor.animate(here,goal-origin,dt,game.current_speed,false)
	for id in sim.buildings:
		var b:Dictionary=sim.buildings[id]
		if b.has("staff_path"):
			var steps:Array=b.staff_path
			var walked:=minf(float(b.staff_step)+subtick*float(sim.rules.dirt_speed),steps.size()-1)
			var j:=mini(floori(walked),steps.size()-2)
			if not exposed(steps[j]):continue
			active[id]=true
			if not actors.has(id):actors[id]=make_actor(b)
			var a:Vector3=game.position_of(steps[j])
			var end:Vector3=game.position_of(steps[j+1])
			var pos:=a.lerp(end,walked-j)
			pos.y=game.landscape.sample(pos.x,pos.z)+.053
			actors[id].actor.animate(pos,end-a,dt,game.current_speed,false)
			actors[id].phase="approach"
			continue
		if not b.done or not b.get("profession_tool",false):continue
		if not ROLES.has(b.type):
			if not exposed(b.flag):continue
			var station:Vector3=game.position_of(b.flag)
			if game.focus.distance_squared_to(station)>625.:continue
			active[id]=true
			if not actors.has(id):actors[id]=make_actor(b)
			if b.type=="sawmill":
				animate_saw(actors[id],b,dt,subtick)
				continue
			var worker=actors[id].actor
			var facing:Vector3=(game.position_of(b.p)-station).normalized()
			station+=Vector3(facing.z,0,-facing.x)*.29+facing*.19
			station.y=game.landscape.sample(station.x,station.z)+.053
			worker.working=b.get("working",false)
			worker.animate(station,facing,dt,0.,false)
			if not b.get("working",false) and (b.type!="geo" or b.occupied):
				actors[id].phase="idle"
				worker.torso.rotation.y=.12*sin(idle_time*1.2+id)
				worker.hips.position.y=.23+.005*sin(idle_time*2.4+id)
				continue
			var seconds:float=(float(b.progress)+subtick) if b.type!="geo" else float(b.get("survey_index",0))*float(sim.catalogue.geo.survey_seconds)+float(b.progress)+subtick
			preload("res://craft_pose.gd").pose(worker,b.type,seconds)
			actors[id].phase="work"
			continue
		active[id]=true
		if not actors.has(id):actors[id]=make_actor(b)
		var entry:Dictionary=actors[id];var actor=entry.actor
		var job:Dictionary=b.get("job",{})
		var phase:String=str(job.get("phase","idle"))
		var p:Vector3=game.position_of(b.flag)
		var dir:=Vector3(0,0,1)
		var path:Array=job.get("path",[])
		var walking:bool=phase in ["outbound","return"] and path.size()>1
		if walking:
			# distance belongs to the sim, in segments from the start of the actual
			# path (return path is reversed by the sim). No speculative progress.
			var dist:=clampf(float(job.get("distance",0.))+subtick*float(sim.job_rules[b.type].speed),0.,float(path.size()-1))
			var j:=mini(floori(dist),path.size()-2)
			var a:Vector3=game.position_of(path[j]);var endpoint:Vector3=game.position_of(path[j+1])
			p=a.lerp(endpoint,dist-j);dir=(endpoint-a).normalized()
		elif phase=="work" and job.has("target"):
			p=game.position_of(job.target)
			# Work faces target from its incoming route.
			if path.size()>1:
				var previous:Vector3=game.position_of(path[path.size()-2])
				dir=(p-previous).normalized()
				p-=dir*.22
		p.y=game.landscape.sample(p.x,p.z)+.053
		var cargo:Dictionary=job.get("cargo",{}) if phase=="return" else {}
		var loaded:=false
		for n in cargo.values():
			if int(n)>0:loaded=true;break
		actor.visible=exposed(Hex.cell(Vector2(p.x,p.z)))
		var speed:float=game.current_speed if walking else 0.
		actor.working=phase=="work"
		actor.animate(p,dir,dt,speed,loaded)
		# Reuse walking and carrying pose but replace the generic crate itself.
		actor.cargo.visible=false
		if phase=="work":
			var progress:float=float(job.get("progress",0.))+subtick
			var period:float={"wood":.86,"quarry":1.08,"forester":1.47}[b.type]
			var t:=fmod(progress/period,1.)
			# Wind up, accelerate into contact, then recover.
			var lift:=smoothstep(.0,.53,t)-smoothstep(.53,.73,t)
			var impact:=smoothstep(.56,.73,t)-smoothstep(.76,1.,t)
			if b.type=="forester":
				actor.torso.rotation.x=.18+.49*lift
				actor.arms[1].rotation.x=-.29-.39*lift
				actor.arms[0].rotation.x=-.35-.38*impact
				actor.hips.position.y-=.036*lift
				for knee in actor.shins:knee.rotation.x=.64*lift
			else:
				var quarry:bool=b.type=="quarry"
				actor.torso.rotation.x=.12-.18*lift+(.51 if quarry else .28)*impact
				actor.torso.rotation.y=(.12 if quarry else .47)*(lift-impact)
				actor.arms[1].rotation.x=-.78-(1.85 if quarry else 1.43)*lift+.38*impact
				actor.forearms[1].rotation.x=-.18-.53*lift
				actor.arms[0].rotation.x=-.53-.36*lift+.23*impact
				actor.hips.position.y-=.021*impact
		update_payload(entry,cargo)
		entry.phase=phase
	for id in actors.keys():
		if active.has(id):continue
		var actor=actors[id].actor
		if actors[id].has("dust"):actors[id].dust.queue_free()
		remove_child(actor);actor.queue_free();actors.erase(id)

func collect_dynamic_actor_meshes()->Array:
	var records:Array=[]
	game.collect_actor_meshes(self,records)
	return records
