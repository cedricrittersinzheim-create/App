extends Node3D
# A read-only view of the opponent's own simulation. No world state is changed here.
const Hex=preload("res://hex_grid.gd")
const Worker=preload("res://worker.gd")
const LoadAnimal=preload("res://load_animal.gd")
const MillSails=preload("res://windmill_sails.gd")
const DETAIL_DIMS={"hq":Vector2(6.089,4.98),"bakery":Vector2(4.986,4.625),"mill":Vector2(4.116,3.923),"sawmill":Vector2(5.605,4.71)}
const RED=Color("#b84039")
var game:Node3D
var opponent
var controller
var reveal_preview:=false
var models:Node3D
var movers:Node3D
var goods:Node3D
var carrier_visuals:Dictionary={}
var builders:Dictionary={}
var swords:Dictionary={}
var battle_movers:Node3D
var flags_visual:Array=[]
var weather_mats:Array=[]
var mill_visuals:Array=[]
var asset_cache:Dictionary={}
var last_revision:=-1
var last_player_revision:=-1
var last_player_terrain_epoch:=-1
var last_logistics_revision:=-1

func setup(parent_game:Node3D,ai_sim,ai_controller=null):
	game=parent_game
	opponent=ai_sim
	controller=ai_controller
	if get_parent()==null:game.add_child(self)
	name="OpponentVisuals"
	if models==null:
		models=Node3D.new();models.name="OpponentStructures";add_child(models)
		movers=Node3D.new();movers.name="OpponentCarriers";add_child(movers)
		goods=Node3D.new();goods.name="OpponentFlagGoods";add_child(goods)
		battle_movers=Node3D.new();battle_movers.name="CrossOwnerBattleActors";add_child(battle_movers)
	rebuild()

func exposed(p:Vector2i)->bool:
	return reveal_preview or (game.sim.tiles.has(p) and game.sim.tiles[p].seen)

func position_of(p:Vector2i)->Vector3:return game.position_of(p)

func rebuild():
	if game==null or opponent==null:return
	for n in [models,movers,goods,battle_movers]:game.clear(n)
	carrier_visuals.clear()
	builders.clear()
	swords.clear()
	flags_visual.clear()
	weather_mats.clear()
	mill_visuals.clear()
	for b in opponent.buildings.values():
		var seen:=false
		for p in opponent.building_cells(b):
			if exposed(p):seen=true;break
		if seen:building_model(b)
	draw_roads()
	draw_borders()
	for p in opponent.flags:
		if exposed(p):draw_flag(p)
	for r in opponent.roads:
		var visible_road:=false
		for p in r.path:
			if exposed(p):visible_road=true;break
		if not visible_road:continue
		var person=Worker.new()
		movers.add_child(person)
		person.setup(opponent.culture,RED.darkened(.1))
		carrier_visuals[r.carrier_id]=person
		if r.get("animal_id",0)>0:
			var animal=LoadAnimal.new()
			animal.name="LoadAnimal";person.add_child(animal);animal.position=Vector3(0,0,-.82)
			animal.setup(opponent.culture,opponent.transport_capacity(r)-1)
	refresh_goods()
	animate(0.,0.)
	last_revision=opponent.revision
	last_player_revision=game.sim.revision
	last_player_terrain_epoch=game.sim.terrain_epoch

func building_model(b:Dictionary):
	var p:=Vector3.ZERO
	var footprint_cells:Array=opponent.building_cells(b)
	for q in footprint_cells:p+=position_of(q)
	p/=footprint_cells.size()
	var size3:=Vector3(b.size.x*.90,.75,b.size.y*.88)
	var max_h:float=game.landscape.sample(p.x,p.z)
	var min_h:=max_h
	for x in [-.5,.5]:
		for z in [-.5,.5]:
			var delta:=Vector3(x*size3.x,0,z*size3.z).rotated(Vector3.UP,-b.rot*PI/3.)
			var height:float=game.landscape.sample(p.x+delta.x,p.z+delta.z)
			max_h=maxf(max_h,height);min_h=minf(min_h,height)
	p.y=max_h+.015
	var structure:=Node3D.new();structure.name="OpponentBuilding_%s"%b.id;models.add_child(structure)
	structure.set_meta("building_type",b.type)
	structure.set_meta("building_id",b.id)
	var footing=game.box(structure,Vector3(p.x,(p.y+min_h-.035)/2.,p.z),Vector3(size3.x,maxf(.06,p.y-min_h+.035),size3.z),Color("#4e4235"))
	footing.rotation.y=-b.rot*PI/3.
	footing.material_override=preload("res://plinth.tres")
	if b.has("fire"):preload("res://fire_effect.gd").attach(structure,p)
	if not b.done:
		var phase:int=b.get("phase",0)
		game.m8_buildings.civil_site(game,structure,b,opponent,p,size3)
		if b.get("builder",0)>0:
			var builder=Worker.new()
			structure.add_child(builder);builder.setup(opponent.culture,RED.darkened(.1))
			builder.set_profession("builder")
			builder.position=p+Vector3(.22,.04,.22)
			var hammer=game.box(builder.arms[1],Vector3(0,-.24,.05),Vector3(.05,.16,.05),Color("#70513c"))
			game.box(hammer,Vector3(0,-.08,0),Vector3(.14,.07,.07),Color("#7f898c"))
			builder.arms[1].rotation.x=-1.05
			builders[b.id]=builder
		return
	var under_attack:bool=controller!=null and controller.battles.any(func(f):return controller.battle_host(f)==opponent and f.target==b.id)
	if not under_attack and b.get("captured",false) and game.sim.enemy_posts.has(b.p):
		for i in game.sim.enemy_posts[b.p].garrison.size():
			game.make_soldier(structure,position_of(b.flag)+Vector3(i*.22-.2,.03,.15),false)
	if not under_attack and b.get("occupied",false) and opponent.military.garrisons.has(b.type):
		for i in range(0,b.get("garrison",[]).size()):
			make_opponent_soldier(structure,position_of(b.flag)+Vector3(i*.39-.65,.03,-.21))
	var model:Node3D=game.m8_buildings.instantiate(game,structure,b,opponent,p,size3)
	if model==null:return
	game.m8_buildings.register_motion(model,b)
	if b.type=="mill":
		var rotor:=model.find_child("MillSails",true,false) as Node3D
		if rotor!=null:rotor.set_script(MillSails);mill_visuals.append(rotor)


func make_opponent_soldier(parent:Node3D,p:Vector3)->Node3D:
	var figure=Worker.new();parent.add_child(figure);figure.setup(opponent.culture,RED.darkened(.1));figure.position=p
	figure.custom_rig=true
	figure.set_profession("soldier")
	if figure.get_script().legacy_for_tests:
		game.box(figure.torso,Vector3(-.15,.12,.13),Vector3(.20,.25,.07),Color("#8b7957"))
	game.box(figure.arms[1],Vector3(0,-.28,.05),Vector3(.045,.38,.035),Color("#a8b2b6"))
	return figure

func draw_flag(p:Vector2i):
	var v:=position_of(p)
	game.box(models,v+Vector3(0,.45,0),Vector3(.065,.90,.065),Color("#513722"))
	var pivot:=Node3D.new();pivot.position=v+Vector3(0,.71,0);models.add_child(pivot);flags_visual.append(pivot)
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(12):
		for j in range(3):
			var pts:=[Vector2(float(i)/12.,float(j)/3.),Vector2(float(i+1)/12.,float(j)/3.),Vector2(float(i+1)/12.,float(j+1)/3.),Vector2(float(i)/12.,float(j+1)/3.)]
			for k in [0,1,2,0,2,3]:
				var q:Vector2=pts[k];st.set_uv(q);st.set_normal(Vector3.FORWARD);st.add_vertex(Vector3(q.x*.59,(q.y-.5)*.38*(1.-q.x*.23),0))
	var node:=MeshInstance3D.new();node.mesh=st.commit()
	var m:=ShaderMaterial.new();m.shader=preload("res://flag.gdshader");m.set_shader_parameter("fabric_color",RED);node.material_override=m
	if opponent.buildings.values().any(func(site):return site.flag==p and site.get("captured",false)):
		m.set_shader_parameter("fabric_color",{"alpine":Color("#319f41"),"highland":Color("#6453cd"),"river":Color("#0facb4")}[game.sim.culture])
	weather_mats.append(m);pivot.add_child(node)

func draw_roads():
	var road_cells_seen:Dictionary={}
	var strips:Array=[SurfaceTool.new(),SurfaceTool.new()]
	var pieces:Array=[0,0]
	for strip in strips:strip.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in opponent.roads:
		if r.get("ferry",false):continue
		var paved:int=1 if r.get("paved",false) else 0
		var strip:SurfaceTool=strips[paved]
		for i in range(1,r.path.size()):
			if not exposed(r.path[i-1]) or not exposed(r.path[i]):continue
			var a:=Hex.world(r.path[i-1]);var b:=Hex.world(r.path[i]);var d:Vector2=(b-a).normalized()
			game.road_patch(strip,a+d*.09,b-d*.09,8,paved==0)
			road_cells_seen[r.path[i-1]]=maxi(paved,road_cells_seen.get(r.path[i-1],0))
			road_cells_seen[r.path[i]]=maxi(paved,road_cells_seen.get(r.path[i],0));pieces[paved]+=1
	for p in road_cells_seen:game.road_joint(strips[road_cells_seen[p]],Hex.world(p))
	for i in range(2):
		if pieces[i]==0:continue
		var mesh_data:ArrayMesh=strips[i].commit()
		if mesh_data==null or mesh_data.get_surface_count()==0:continue
		var mesh:=MeshInstance3D.new();mesh.name="OpponentPavedRoads" if i==1 else "OpponentDirtRoads";mesh.mesh=mesh_data
		var m:=ShaderMaterial.new();m.shader=preload("res://paved.gdshader") if i==1 else preload("res://road.gdshader")
		mesh.material_override=m;weather_mats.append(m);mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;models.add_child(mesh)

func draw_borders():
	var edges:Array=[]
	for edge in opponent.border_segments(1,false):
		if exposed(Hex.cell((edge[0]+edge[1])*.5)):edges.append(edge)
	preload("res://frontier.gd").draw(models,edges,game.landscape,RED,"OpponentBorder")

func refresh_goods():
	game.clear(goods)
	for p in opponent.flags:
		if not exposed(p):continue
		var base:=position_of(p)
		for i in range(opponent.flags[p].size()):
			var parcel:Dictionary=opponent.flags[p][i]
			var x:float=.15+(i%3)*.125;var z:float=-.19+((i/3)%2)*.13;var y:float=.07+(i/6)*.108
			var world_pos:=base+Vector3(x,y,z);world_pos.y=game.landscape.sample(world_pos.x,world_pos.z)+y
			if not preload("res://wares.gd").show_item(goods,parcel.res,world_pos,.12):game.box(goods,world_pos,Vector3(.115,.10,.115),game.goods_color(parcel.res))
	last_logistics_revision=opponent.logistics_revision

func animate(dt:float,subtick:float=0.):
	if game==null or opponent==null:return
	if last_logistics_revision!=opponent.logistics_revision:refresh_goods()
	for r in opponent.roads:
		if not carrier_visuals.has(r.carrier_id):continue
		var person=carrier_visuals[r.carrier_id]
		var moving:bool=r.state=="moving"
		var pos:float=clampf(r.t+(subtick*r.dir*opponent.transport_speed(r)/float(r.path.size()-1) if moving else 0.),0.,1.)*(r.path.size()-1)
		var j:=mini(floori(pos),r.path.size()-2)
		var p:=position_of(r.path[j]).lerp(position_of(r.path[j+1]),pos-j)
		p.y=game.landscape.sample(p.x,p.z)+.053
		person.visible=exposed(Hex.cell(Vector2(p.x,p.z))) and game.m8_visible(p)
		if not person.visible:
			person.position=p
			continue
		var dir:Vector3=(position_of(r.path[j+1])-position_of(r.path[j])).normalized()*r.dir
		var speed:float=game.current_speed*opponent.transport_speed(r)/float(opponent.rules.dirt_speed) if moving else 0.
		person.animate(p,dir,dt,speed,not r.cargo.is_empty())
		preload("res://wares.gd").carry(person,r.cargo[0].res if not r.cargo.is_empty() else "")
		if r.cargo.size()>0:
			for child in person.cargo.get_children():
				if child is MeshInstance3D:child.material_override.albedo_color=game.goods_color(r.cargo[0].res)
		var animal=person.get_node_or_null("LoadAnimal")
		if animal!=null:
			var extra:Array=[]
			for n in range(1,r.cargo.size()):extra.append(game.goods_color(r.cargo[n].res))
			animal.position.y=game.landscape.sample(animal.global_position.x,animal.global_position.z)-person.global_position.y+.053;animal.update_load(extra,dt,speed,r.cargo)
	for id in builders:
		var b:Dictionary=opponent.buildings[id];var builder=builders[id]
		if b.has("crew_path"):
			var steps:Array=b.crew_path
			var walked:=minf(float(b.crew_step)+subtick*float(opponent.rules.dirt_speed),steps.size()-1)
			var j:=mini(floori(walked),steps.size()-2)
			builder.visible=exposed(steps[j])
			var a=position_of(steps[j])
			var end=position_of(steps[j+1])
			var pos=a.lerp(end,walked-j)
			pos.y=game.landscape.sample(pos.x,pos.z)+.053
			builder.animate(pos,end-a,dt,game.current_speed,false)
			continue
		builder.working=b.get("phase_paid",false)
		builder.apply_costume(false,false)
		builder.arms[1].rotation.x=-.8+sin(float(b.progress)*9.)*.45 if b.get("phase_paid",false) else -.2
	for m in weather_mats:game.weather.apply_material(m)
	for flag in flags_visual:flag.rotation.y=game.banner_angle()
	for rotor in mill_visuals:rotor.wind_factor=game.weather.strength;rotor.running=game.weather.effects
	animate_battles(dt)

# Controller battles are real units transferred out of garrison by the world rules.
# Motion reads controller distance; no simulated hit/arrival is caused here.
func animate_battles(dt:float):
	if controller==null:return
	var active:Dictionary={}
	for battle in controller.battles:
		var path:Array=battle.path
		if path.size()<2:continue
		var distance:=clampf(float(battle.distance),0.,float(path.size()-1))
		var j:=mini(floori(distance),path.size()-2)
		var a:=position_of(path[j]);var b:=position_of(path[j+1])
		var direction:Vector3=(b-a).normalized()
		var host=controller.battle_host(battle)
		if not host.buildings.has(battle.target):continue
		var flag=position_of(host.buildings[battle.target].flag)
		var center:Vector3=flag+Vector3(0,0,.62)
		var arrival=smoothstep(0.,1.,1.-(path.size()-1.-distance)/3.)
		var engaged:bool=battle.state=="duel"
		if engaged:direction=Vector3.RIGHT
		var lateral:=Vector3(-direction.z,0,direction.x).normalized()
		var guards:Array=controller.defenders(battle)
		var pairs=mini(guards.size(),battle.units.size())
		var culture:String=opponent.culture if int(battle.side)==2 else game.sim.culture
		var color:Color=RED.darkened(.1) if int(battle.side)==2 else Color("#4b6685")
		for i in range(battle.units.size()):
			var unit:Dictionary=battle.units[i]
			var key:="%s_%s_%s"%[battle.side,battle.id,unit.id]
			active[key]=true
			if not swords.has(key):
				var actor=Worker.new()
				actor.custom_rig=true
				battle_movers.add_child(actor)
				actor.setup(culture,color)
				actor.set_profession("soldier")
				if actor.get_script().legacy_for_tests:
					game.box(actor.torso,Vector3(-.15,.12,.13),Vector3(.20,.25,.07),Color("#8b7957"))
				game.box(actor.arms[1],Vector3(0,-.28,.05),Vector3(.045,.38,.035),Color("#a8b2b6"))
				swords[key]=actor
			var actor=swords[key]
			var pos:Vector3=a.lerp(b,distance-j)+lateral*(i-(battle.units.size()-1)*.5)*.24
			var marching:bool=battle.state=="march"
			var slot:Vector3=center+formation(i,pairs,false,battle.duel)
			pos=pos.lerp(slot,arrival)
			pos.y=game.landscape.sample(pos.x,pos.z)+.053
			actor.visible=exposed(Hex.cell(Vector2(pos.x,pos.z)))
			actor.working=not marching and i<pairs
			actor.animate(pos,(slot-actor.position).normalized() if marching and arrival>.05 else direction,dt,game.current_speed*1.35 if marching else 0.,false)
			if not marching and i<pairs:preload("res://battle_pose.gd").apply(actor,battle.duel+.055*(i%3),false)
		if not guards.is_empty():
			for i in guards.size():
				var key:="defender_%d_%d"%[battle.id,guards[i].id]
				active[key]=true
				var slot:Vector3=center+formation(i,pairs,true,battle.duel)
				var stand:Vector3=flag+Vector3(i*.39-.65,.03,-.21)
				var pos:=stand.lerp(slot,arrival)
				pos.y=game.landscape.sample(pos.x,pos.z)+.053
				if not swords.has(key):swords[key]=game.make_soldier(battle_movers,pos,battle.side==1)
				var guard=swords[key]
				guard.visible=exposed(battle.path.back())
				guard.working=engaged and i<pairs
				guard.animate(pos,Vector3.LEFT if engaged else (slot-stand).normalized(),dt,game.current_speed*1.35 if not engaged and arrival>0. else 0.,false)
				if engaged and i<pairs:preload("res://battle_pose.gd").apply(guard,battle.duel+.055*(i%3),true)
	for key in swords.keys():
		if active.has(key):continue
		var actor=swords[key]
		battle_movers.remove_child(actor);actor.queue_free();swords.erase(key)

func collect_dynamic_actor_meshes()->Array:
	var records:Array=[]
	for layer in [movers,battle_movers]:
		if layer!=null:game.collect_actor_meshes(layer,records)
	return records

static func formation(i:int,pairs:int,guard:bool,phase:float)->Vector3:
	var side=1. if guard else -1.
	var row=i if i<pairs else (i-pairs)%4
	var forward=.24-.055*sin(phase*5.7+row*.35) if i<pairs else .82+.5*floorf((i-pairs)/4.)
	# Partners share a lateral lane. Reserves stay behind the front.
	var lane:=float(row)*.68+.055*sin(row*3.+phase*5.)
	var stagger:=.13*sin(row*2.4)
	return Vector3(side*forward+stagger,0,lane)
