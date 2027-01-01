extends SubViewportContainer
const Hex=preload("res://hex_grid.gd")
const Worker=preload("res://worker.gd")
class TerrainData:
	var tiles:Dictionary={}
	var occupied:Dictionary={}
	var flags:Dictionary={}
	var road_cells:Dictionary={}
	var culture:String
	var seed_value:int
	func owned(p):return tiles[p].owned
var net
var scene:=SubViewport.new()
var camera:=Camera3D.new()
var landscape=preload("res://landscape.gd").new()
var model_set=preload("res://m8_buildings.gd").new()
var ground:=Node3D.new()
var town:=Node3D.new()
var walkers:Dictionary={}
var figures:=Node3D.new()
var focus:=Vector3.ZERO
var yaw:=.64
var terrain_key:=0
var town_key:=0
var culture:=""
var ready_map:=false
var count:=0
var home:=Vector3.ZERO

static func packed_cell(p:Vector2i)->int:return p.x+256*p.y
static func cell(raw)->Vector2i:return Vector2i(int(raw)%256,int(raw)>>8)

static func describe(s)->Array:
	var cells:Array=[]
	for p in s.tiles:
		var t:Dictionary=s.tiles[p]
		if not t.seen:continue
		var bits:=int(t.water)+2*int(t.rock)+4*int(s.owned(p))+8*int(s.occupied.has(p))+16*int(s.flags.has(p))+32*int(s.road_cells.has(p))+64*int(s.get_meta("winter",false))
		cells.append([packed_cell(p),roundi(t.height*1000.),bits,t.trees])
	var houses:Array=[]
	for b in s.buildings.values():
		var center:=Vector2.ZERO
		var footprint:Array=s.building_cells(b)
		for p in footprint:center+=Hex.world(p)
		center/=footprint.size()
		houses.append([b.id,b.type,center.x,center.y,b.rot,b.size.x,b.size.y,b.done])
	if s.rival():
		var other=s.rival()
		for b in other.buildings.values():
			if not s.tiles[b.p].seen:continue
			var center:=Vector2.ZERO
			var footprint:Array=other.building_cells(b)
			for p in footprint:center+=Hex.world(p)
			center/=footprint.size()
			houses.append([-b.id,b.type,center.x,center.y,b.rot,b.size.x,b.size.y,b.done,other.culture])
	var roads:Array=[]
	for road in s.roads:
		if not road.get("ferry",false):roads.append(road.path.map(packed_cell))
	return [s.culture,s.seed_value,packed_cell(s.start),cells,houses,roads]

static func traffic(s,controller=null,side:int=1)->Array:
	var actors:Array=[]
	for road in s.roads:
		var path:Array=road.get("approach",road.path)
		if path.size()<2:continue
		var step:float=clampf(road.get("walked",road.t*(path.size()-1)),0.,path.size()-1)
		var k:=mini(floori(step),path.size()-2)
		var pos:=Hex.world(path[k]).lerp(Hex.world(path[k+1]),step-k)
		var row=[road.carrier_id,pos.x,pos.y,not road.cargo.is_empty()]
		if road.get("ferry",false):row.append("boat")
		actors.append(row)
	if s.buildings[1].has("realm"):
		var voyage=s.buildings[1].realm.voyage
		if not voyage.is_empty():
			var water_pos=Hex.world(voyage.path[voyage.index])
			actors.append([0,water_pos.x,water_pos.y,true,"boat"])
	if controller and controller.active:
		for fight in controller.battles:
			var segment:=mini(int(fight.distance),fight.path.size()-2)
			var pos:=Hex.world(fight.path[segment]).lerp(Hex.world(fight.path[segment+1]),float(fight.distance)-segment)
			var tile:=Hex.cell(pos)
			if not s.tiles.has(tile) or not s.tiles[tile].seen:continue
			if fight.state=="duel":
				var defending=controller.human if fight.side==2 else controller.ai
				pos=Hex.world(defending.buildings[fight.target].flag)
			for i in range(fight.units.size()):
				actors.append([-int(fight.id)*20-i,pos.x+.23*i,pos.y+.18,false,side!=fight.side,fight.state=="duel",fight.duel])
			if fight.state=="duel":
				var defending=controller.human if fight.side==2 else controller.ai
				var post:Dictionary=defending.buildings[fight.target]
				for i in range(post.get("garrison",[]).size()):
					actors.append([-int(fight.id)*20-10-i,pos.x+.23*i,pos.y-.21,false,side==fight.side,true,float(fight.duel)])
	return actors

func setup(connection):
	net=connection
	stretch=true
	add_child(scene)
	scene.own_world_3d=true
	scene.render_target_update_mode=SubViewport.UPDATE_WHEN_VISIBLE
	scene.add_child(camera)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=12.
	var light:=DirectionalLight3D.new()
	scene.add_child(light)
	light.rotation_degrees=Vector3(-48,-53,0)
	light.shadow_enabled=true
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("#162b30")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("#d4d7cb")
	env.ambient_light_energy=.72
	camera.environment=env
	scene.add_child(ground)
	scene.add_child(town)
	scene.add_child(figures)
	update_camera()

func update_camera():
	camera.position=focus+Vector3(sin(yaw),1.,cos(yaw))*60.
	camera.look_at(focus)
func _gui_input(event):
	if event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_LEFT and net.selected_site:
			net.place_here(landscape.ray_pick(camera.project_ray_origin(event.position),camera.project_ray_normal(event.position)))
			return
		if event.button_index==MOUSE_BUTTON_LEFT and net.map_tool.selected>0:
			net.map_click(landscape.ray_pick(camera.project_ray_origin(event.position),camera.project_ray_normal(event.position)))
			return
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			camera.size=clampf(camera.size*(.87 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1.15),5.,32.)
	elif event is InputEventMagnifyGesture:
		camera.size=clampf(camera.size/maxf(.1,event.factor),5.,32.)
	elif event is InputEventMouseMotion:
		if event.button_mask&MOUSE_BUTTON_MASK_RIGHT:yaw-=event.relative.x*.008
		elif event.button_mask&MOUSE_BUTTON_MASK_LEFT:
			var move:=Vector3(event.relative.x,0,event.relative.y*1.41).rotated(Vector3.UP,yaw)
			focus-=move*camera.size/maxf(1.,size.y)
		update_camera()

func at(x:float,z:float)->Vector3:return Vector3(x,landscape.sample(x,z),z)
func clear_group(group:Node):
	for child in group.get_children():
		group.remove_child(child)
		child.queue_free()
func refresh(data:Array):
	if data.size()!=6 or data[0] not in ["alpine","river","highland"]:return
	for i in [3,4,5]:
		if not data[i] is Array:return
	if data[3].size()>65536 or data[4].size()>2048 or data[5].size()>4096:return
	var map:=TerrainData.new()
	map.culture=data[0]
	map.seed_value=int(data[1])
	var grid_hash:=hash([data[0],data[1],data[3]])
	var game=net.menu.game
	if grid_hash!=terrain_key or not ready_map:
		for row in data[3]:
			if not row is Array or row.size()!=4:return
			var p:=cell(row[0])
			var bits:=int(row[2])
			if map.tiles.is_empty():map.set_meta("winter",bool(bits&64))
			map.tiles[p]={"height":float(row[1])*.001,"water":bool(bits&1),"rock":bool(bits&2),"owned":bool(bits&4),"trees":int(row[3]),"seen":true}
			if bits&8:map.occupied[p]=true
			if bits&16:map.flags[p]=true
			if bits&32:map.road_cells[p]=true
		if map.tiles.is_empty():return
		clear_group(ground)
		landscape.setup(map)
		landscape.build(ground)
		terrain_key=grid_hash
		var start:=Hex.world(cell(data[2]))
		home=at(start.x,start.y)
		if not ready_map:focus=home;update_camera()
	var new_key:=hash([grid_hash,data[4],data[5]])
	if ready_map and new_key==town_key:return
	clear_group(town)
	culture=map.culture
	count=0
	for row in data[4]:
		if not row is Array or row.size() not in [8,9] or not row[1] is String or not row[1].is_valid_identifier():continue
		var pos:=at(row[2],row[3])+Vector3.UP*.055
		var dims:=Vector3(clampf(row[5],1.,6.)*.84,.7,clampf(row[6],1.,6.)*.82)
		var b:={"id":int(row[0]),"type":row[1],"rot":int(row[4])}
		var base=game.box(town,pos-Vector3.UP*.06,Vector3(dims.x,.13,dims.z),Color("#795634"))
		base.rotation.y=-b.rot*PI/3.
		var owner=map
		if row.size()==9:
			if row[8] not in ["alpine","highland","river"]:continue
			owner=TerrainData.new()
			owner.culture=row[8]
			game.box(town,pos+Vector3.UP*1.6,Vector3(.34,.18,.04),Color("#bc2c21"))
		if row[7]:model_set.instantiate(game,town,b,owner,pos,dims)
		else:
			for side in [-1,1]:
				game.box(town,pos+Vector3(side*.27,.26,0),Vector3(.06,.52,.06),Color("#ad8046"))
			game.box(town,pos+Vector3.UP*.48,Vector3(.66,.09,.11),Color("#eac477"))
		count+=1
	for road in data[5]:
		if not road is Array or road.size()<2:continue
		for i in range(1,road.size()):
			var a:=Hex.world(cell(road[i-1]))
			var b:=Hex.world(cell(road[i]))
			var first:=at(a.x,a.y)
			var last:=at(b.x,b.y)
			var strip=game.box(town,(first+last)*.5+Vector3.UP*.036,Vector3(.19,.035,first.distance_to(last)+.1),Color("#73563b"))
			if first.distance_squared_to(last)>.01:strip.look_at(last+Vector3.UP*.036)
	var edges:Array=[]
	for cell in landscape.sim.tiles:
		if not landscape.sim.owned(cell):continue
		for i in range(6):
			var other:Vector2i=cell+Hex.DIRS[i]
			if not landscape.sim.tiles.has(other) or not landscape.sim.owned(other):
				edges.append([Hex.corner_world(cell,i-1),Hex.corner_world(cell,i)])
	preload("res://frontier.gd").draw(town,edges,landscape,Color("#de432f"),"TerritoryBorder")
	for p in landscape.sim.flags:
		var point:=Hex.world(p)
		var pos:=at(point.x,point.y)
		game.box(town,pos+Vector3.UP*.45,Vector3(.065,.9,.065),Color("#704324"))
		game.box(town,pos+Vector3(.27,.71,0),Vector3(.54,.36,.026),Color("#b93223"))
	ready_map=true
	town_key=new_key

func move_people(rows:Array):
	if not ready_map:return
	var keep:Dictionary={}
	for row in rows.slice(0,512):
		if not row is Array or row.size() not in [4,5,7]:continue
		var id:=int(row[0])
		keep[id]=true
		var p:=at(row[1],row[2])+Vector3.UP*.06
		if row.size()==5 and row[4]=="boat":
			p.y=.09
			if not walkers.has(id):
				var ship=Node3D.new()
				figures.add_child(ship)
				net.menu.game.box(ship,Vector3.ZERO,Vector3(.32,.13,.86),Color("#824e27"))
				net.menu.game.box(ship,Vector3.UP*.43,Vector3(.48,.43,.045),Color("#f4dfb1"))
				net.menu.game.box(ship,Vector3.UP*.35,Vector3(.048,.78,.045),Color("#4f3c21"))
				ship.position=p
				walkers[id]={"actor":ship,"duel":-1.,"boat":true}
			walkers[id].target=p
			continue
		if not walkers.has(id):
			var actor
			if row.size()==7:
				actor=net.menu.game.make_soldier(figures,p,row[4])
				actor.set_meta("unit_id",id)
			else:
				actor=Worker.new()
				scene.add_child(actor)
				actor.setup(culture,Color("#bb642f"))
			walkers[id]={"actor":actor,"target":p,"loaded":false}
		walkers[id].target=p
		walkers[id].loaded=row[3]
		walkers[id].duel=float(row[6]) if row.size()==7 and row[5] else -1.
	for id in walkers.keys():
		if not keep.has(id):
			walkers[id].actor.queue_free()
			walkers.erase(id)

func _process(dt):
	if not is_visible_in_tree():return
	for w in walkers.values():
		var actor=w.actor
		var d:Vector3=w.target-actor.position
		var moving:=d.length_squared()>.002
		if w.get("boat",false):
			if moving:actor.rotation.y=atan2(d.x,d.z)
			actor.position=actor.position.move_toward(w.target,dt*1.6)
			continue
		var next:Vector3=actor.position.move_toward(w.target,dt*2.) if actor.initialized else w.target
		actor.animate(next,Vector3(d.x,0,d.z) if moving else actor.transform.basis.z,dt,1. if moving else 0.,w.loaded)
		if w.duel>=0.:
			var defending:bool=absi(int(actor.get_meta("unit_id",0)))%20>=10
			actor.rotation.y=0. if defending else PI
			preload("res://battle_pose.gd").apply(actor,w.duel,defending)
