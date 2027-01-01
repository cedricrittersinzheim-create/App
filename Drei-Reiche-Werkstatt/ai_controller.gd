extends RefCounted
const Sim=preload("res://simulation.gd")
const Hex=preload("res://hex_grid.gd")
var human
var ai
var active:=false
var guest_controlled:=false
var difficulty:="normal"
var config:Dictionary={}
var settings:Dictionary={}
var base_settings:Dictionary={}
var endless_tier:=0
var since_plan:=0.0
var since_attack:=0.0
var decisions:=0
var events:Array=[]
var battles:Array=[]
var next_battle:=1
var last_ai_revision:=-1
var last_human_revision:=-1
var last_ai_claim_hash:=0
var last_human_claim_hash:=0

func setup(player,level:String):
	island=null;island_planner=null;island_until=0
	human=player
	config=JSON.parse_string(FileAccess.get_file_as_string("res://DATADAV/ai.json"))
	difficulty=level
	settings=config.difficulties[difficulty].duplicate(true)
	base_settings=settings.duplicate(true)
	endless_tier=0
	var cultures=["alpine","highland","river"]
	var c:String=cultures[(cultures.find(human.culture)+1)%3]
	ai=Sim.new()
	ai.setup(c,human.seed_value,human.size)
	# Symmetric starter terrain at world generation, before either player acts.
	# Both owners see the same resulting map, but exploration is private.
	var offset_scale:int=1 if human.size<=64 else (2 if human.size<=128 else 3)
	var raw_anchor:Vector2i=human.start+Vector2i(-14*offset_scale,-13*offset_scale)
	var anchor:Vector2i=Vector2i(clampi(raw_anchor.x,10,human.size-11),clampi(raw_anchor.y,10,human.size-11))
	prepare_starter(human,anchor)
	human.enemy_posts.clear()
	ai.tiles=human.tiles.duplicate(true)
	ai.stone_reserves=human.stone_reserves.duplicate(true)
	for p in ai.tiles:ai.tiles[p].known=false;ai.tiles[p].seen=false
	ai.start=anchor
	ai.buildings.clear();ai.flags.clear();ai.occupied.clear();ai.road_cells.clear();ai.roads.clear();ai.graph.reset();ai.reserved.clear();ai.enemy_posts.clear()
	var hq:Dictionary={"id":1,"type":"hq","p":anchor,"rot":0,"size":Vector2i(2,2),"flag":anchor+Vector2i(0,2),"done":true,"stock":{},"requested":{},"progress":0.0,"occupied":false,"pending":{}}
	ai.buildings[1]=hq;ai.hq_flag=hq.flag
	for p in ai.building_cells(hq):ai.occupied[p]=1
	human.rival_ref=weakref(ai);ai.rival_ref=weakref(human)
	ai.update_fog()
	var flag_added:bool=ai.add_flag(ai.hq_flag)
	assert(flag_added)
	human.update_fog()
	active=true
	since_plan=0.;since_attack=0.;decisions=0;events.clear();battles.clear();next_battle=1
	last_ai_revision=-1;last_human_revision=-1;last_ai_claim_hash=0;last_human_claim_hash=0

func prepare_starter(s,anchor:Vector2i):
	for p in Hex.range_cells(anchor,3):
		if not s.tiles.has(p):continue
		s.tiles[p].height=0.;s.tiles[p].water=false;s.tiles[p].trees=0;s.tiles[p].ore="";s.tiles[p].reserve=0;s.tiles[p].rock=false;s.stone_reserves.erase(p)
	for q in s.cells(anchor+Vector2i(5,2),Vector2i(3,3)):
		if not s.tiles.has(q):continue
		s.tiles[q].water=true;s.tiles[q].height=0.;s.tiles[q].trees=0;s.tiles[q].ore="";s.tiles[q].reserve=0;s.tiles[q].rock=false;s.stone_reserves.erase(q)
	for i in range(6):
		var p:=anchor+Vector2i(i*2-4,-6)
		if not s.tiles.has(p):continue
		s.tiles[p].ore=s.ore_types[i];s.tiles[p].reserve=int(s.industry.ore_deposit);s.tiles[p].water=false;s.tiles[p].trees=0;s.tiles[p].rock=true;s.stone_reserves.erase(p)
		for q in Hex.range_cells(p,1):
			if s.tiles.has(q) and not s.tiles[q].water:s.tiles[q].height=minf(float(s.tiles[q].height),.35)
	for p in [anchor+Vector2i(-5,0),anchor+Vector2i(-5,1),anchor+Vector2i(5,0)]:
		if not s.tiles.has(p):continue
		s.tiles[p].trees=4;s.tiles[p].water=false
	for p in [anchor+Vector2i(6,0),anchor+Vector2i(6,1)]:
		if not s.tiles.has(p):continue
		s.tiles[p].rock=true;s.tiles[p].water=false;s.stone_reserves[p]=int(s.construction.quarry.capacity)

func tick(dt:float):
	if not active:return
	# Both owners obtain identical simulation time and physical resources.
	human.sync_resources_to(ai)
	ai.tick(dt)
	if island!=null:island_tick(dt)
	ai.sync_resources_to(human)
	if not guest_controlled:
		since_plan+=dt;since_attack+=dt
	if not guest_controlled and since_plan>=float(settings.interval):
		since_plan-=float(settings.interval);balance_production();plan()
	if not guest_controlled and since_attack>=float(settings.attack_check):
		since_attack-=float(settings.attack_check)
		if settings.aggression:consider_attack()
	advance_battles(dt)
	if human.simulation_ticks%10==0:
		preload("res://endless.gd").scale_difficulty(self)
		check_result()
	var ah:=claim_hash(ai)
	var ph:=claim_hash(human)
	if ah!=last_ai_claim_hash:
		last_ai_claim_hash=ah;human.revision+=1
	if ph!=last_human_claim_hash:
		last_human_claim_hash=ph;ai.revision+=1
	last_ai_revision=ai.revision

func count_type(type:String)->int:
	var n:=0
	for b in ai.buildings.values():
		if b.type==type and not b.has("fire") and not b.get("captured",false):n+=1
	return n

func construction_sites()->int:
	var n:=0
	for b in ai.buildings.values():
		if not b.done:n+=1
	return n

func plan():
	decisions+=1
	secure_frontier()
	if ai.buildings.size()>=int(settings.max_buildings) or construction_sites()>=int(settings.max_sites):return
	var priorities:Array=[]
	var labor_cap:int=int(ai.industry.labor_capacity)+int(preload("res://realms.gd").state(ai).people)
	if ai.professions.size()>=labor_cap-2 and count_type("house")<6:priorities.append("house")
	if int(ai.stock.get("wood",0))<6 and count_type("wood")<2:priorities.append("wood")
	if ai.culture!="river" and int(ai.stock.get("boards",0))<8 and count_type("sawmill")<2:priorities.append("sawmill")
	if ai.culture=="river" and int(ai.stock.get("clay",0))<8 and count_type("clay")<2:priorities.append("clay")
	if int(ai.stock.get("stone",0))<8 and count_type("quarry")<2:priorities.append("quarry")
	if int(ai.stock.get("fish",0))<3 and count_type("fish")<2:priorities.append("fish")
	if count_type("tower")==0 and ai.buildings.size()>={"easy":13,"normal":9,"hard":7}[difficulty]:priorities.append("tower")
	for type in config.plans[ai.culture]:
		if count_type(type)==0:priorities.append(type)
	for type in priorities:
		if not ai.catalogue.has(type) or not ai.catalogue[type].enabled:continue
		if type in ["smelter","smith","armory","barracks","mint"] and (count_type("iron")==0 or count_type("coal")==0):continue
		var affordable:=true
		for res in ai.catalogue[type].cost:
			if int(ai.stock.get(res,0))<int(ai.catalogue[type].cost[res]):affordable=false
		if not affordable:continue
		if try_build(type):return
	# No viable legal action: wait. No hidden stock grants.

func protected_stone(cell:Vector2i)->bool:
	if ai.stone_reserves.get(cell,0)<=0:return false
	for site in ai.buildings.values():
		if site.type=="quarry" and Hex.distance(cell,site.p)<=int(ai.job_rules.quarry.radius):return true
	return false

func try_build(type:String)->bool:
	var target:Vector2i=ai.start
	var exp_r:int=int(settings.get("expand_radius",22))
	if ai.mine_ore(type)!="":
		for p in Hex.range_cells(ai.start,exp_r):
			if ai.tiles.has(p) and ai.tiles[p].known and ai.tiles[p].ore==ai.mine_ore(type) and int(ai.tiles[p].reserve)>0:target=p;break
	elif type=="geo":target=ai.start+Vector2i(-2,-4)
	elif type in ["fish","clay","irrigation"]:target=ai.start+Vector2i(4,2)
	elif type=="quarry":target=ai.start+Vector2i(5,0)
	elif type=="wood":target=ai.start+Vector2i(-4,0)
	elif type in ["tower","fortress"]:
		var dir:Vector2i=(human.start-ai.start) if human!=null else Vector2i(6,4)
		var step:Vector2i=Vector2i(clampi(dir.x,-8,8),clampi(dir.y,-8,8))
		target=ai.start+step
	var cand_map:Dictionary={}
	for p in Hex.range_cells(ai.start,10):cand_map[p]=true
	for b in ai.buildings.values():
		if b.done and ai.military.garrisons.has(b.type) and not b.get("captured",false):
			var gr:int=mini(int(ai.military.garrisons[b.type].radius),exp_r)
			for p in Hex.range_cells(b.p,gr):
				if Hex.distance(p,ai.start)<=exp_r:cand_map[p]=true
	var candidates:Array=cand_map.keys()
	candidates.sort_custom(func(a,b):return Hex.distance(a,target)<Hex.distance(b,target))
	var ore:String=ai.mine_ore(type)
	for p in candidates:
		if ore!="" and (not ai.tiles.has(p) or not ai.tiles[p].known or ai.tiles[p].ore!=ore or ai.tiles[p].reserve<=0):continue
		for rot in range(6):
			if ai.placement(type,p,rot)!="":continue
			var fp:Dictionary=ai.footprint(type,p,rot)
			# Preserve exposed stone deposits for quarry workers, including the entrance.
			if protected_stone(fp.flag) or fp.cells.any(protected_stone):continue
			var attached:bool=ai.flags.has(fp.flag) or ai.road_cells.has(fp.flag)
			var path:Array=[fp.flag] if attached else route_to_network(fp.flag,fp.cells)
			if path.is_empty():continue
			var id:int=ai.place(type,p,rot)
			if id<=0:continue
			var connected:bool=attached or ai.connect_road(path)
			if not connected:
				ai.dismantle(id)
				continue
			events.append({"tick":ai.simulation_ticks,"type":type,"id":id,"p":p,"road":path.size()})
			return true
	return false

func route_to_network(start:Vector2i,footprint:Array)->Array:
	var queue:Array=[start]
	var previous:Dictionary={start:start}
	var cursor:=0
	var max_dist:int=maxi(28,int(settings.get("expand_radius",22))+6)
	while cursor<queue.size() and cursor<1600:
		var p:Vector2i=queue[cursor];cursor+=1
		if Hex.distance(p,start)>max_dist:continue
		if p!=start and ai.flags.has(p):
			# Existing flag -> prospective building entrance, all individual adjacent Hexes.
			var path:Array=[p]
			while path.back()!=start:path.append(previous[path.back()])
			return path
		for d in Hex.DIRS:
			var q:Vector2i=p+d
			if previous.has(q) or footprint.has(q) or not ai.tiles.has(q) or not ai.owned(q) or ai.foreign_occupied(q) or ai.job_claims.has(q) or (ai.rival()!=null and ai.rival().job_claims.has(q)):continue
			var t:Dictionary=ai.tiles[q]
			if t.water or t.trees>0 or t.ore!="" or protected_stone(q) or ai.occupied.has(q) or ai.road_cells.has(q):continue
			if absf(float(t.height)-float(ai.tiles[p].height))>float(ai.build_rules.road.max_slope):continue
			previous[q]=p;queue.append(q)
	return []

func secure_frontier():
	if difficulty=="easy" or ai.stock.get("boards",0)<8:return
	for post in ai.buildings.values():
		if not ai.military.garrisons.has(post.type) or not post.occupied:continue
		if post.get("fortifying",false) or post.get("fortified",false):continue
		if ai.route(ai.hq_flag,post.flag).is_empty():continue
		var threatened:=battles.any(func(fight):return fight.side==1 and fight.target==post.id)
		if threatened or difficulty=="hard":
			ai.fortify(post)
			return

const Combat=preload("res://combat.gd")

func power(s,post:Dictionary={})->float:
	var power_value:float=float(s.military.culture_power[s.culture])*s.ranged_bonus()
	if post.get("fortified",false):power_value*=float(s.military.palisade_power)
	return power_value

func consider_attack():
	if not settings.aggression:return
	var choices:Array=[]
	for b in ai.buildings.values():
		if not b.occupied or b.get("garrison",[]).is_empty():continue
		if battles.any(func(fight):return battle_host(fight)==ai and fight.target==b.id):continue
		var targets=human.buildings.values()
		for lost in ai.buildings.values():
			if lost.get("captured",false) and human.enemy_posts.has(lost.p):targets.append(lost)
		for e in targets:
			var reclaim:bool=e.get("captured",false)
			if not ai.tiles[e.p].seen:continue
			if reclaim and not human.enemy_posts.has(e.p):continue
			if not reclaim and not e.occupied:continue
			var guards:Array=human.enemy_posts[e.p].garrison if reclaim else e.get("garrison",[])
			if guards.is_empty():continue
			if battles.any(func(fight):return fight.side==2 and fight.target==e.id and fight.get("reclaim",false)==reclaim):continue
			var sent:=0
			var losses:=0
			for n in range(1,b.garrison.size()+1):
				if n==b.garrison.size() and int(ai.stock.get("soldier",0))==0:break
				var casualties:=Combat.losses(ai.military,b.garrison.slice(0,n),guards,power(ai),power(human,e))
				if casualties<n:
					sent=n
					losses=casualties
					break
			if sent==0:continue
			var path:Array=ai.army_path(b.p,e.p)
			if path.size()<2:continue
			var score:int=path.size()+losses*24+(12 if sent==b.garrison.size() else 0)
			if difficulty=="hard":
				score-=int(human.military.garrisons[e.type].radius)*2
				score+=8 if e.get("fortified",false) else 0
				# Prefer targets that are difficult for their owner to reinforce.
				var supply:Array=human.route(e.flag,human.hq_flag)
				score-=6 if supply.is_empty() else mini(5,supply.size())
				if b.garrison.size()-sent<2 and not b.get("fortified",false):score+=6
			choices.append({"cost":score-8 if reclaim else score,"source":b.id,"target":e.id,"amount":sent,"reclaim":reclaim})
	if choices.is_empty():return
	choices.sort_custom(func(a,b):return a.cost<b.cost)
	var best:Dictionary=choices.front()
	launch(2,best.source,best.target,best.amount,best.reclaim)

func launch(side:int,source:int,target:int,count:int=0,reclaim:bool=false)->String:
	var attacker=human if side==1 else ai
	if preload("res://realms.gd").state(attacker).peace>attacker.simulation_ticks:return "Waffenruhe"
	var defender=ai if side==1 else human
	var host=attacker if reclaim else defender
	if not attacker.buildings.has(source) or not host.buildings.has(target):return "Ungültiges Ziel"
	var a:Dictionary=attacker.buildings[source];var d:Dictionary=host.buildings[target]
	if not a.get("occupied",false) or a.get("garrison",[]).is_empty():return "Keine Besatzung"
	if reclaim:
		if not d.get("captured",false) or not defender.enemy_posts.has(d.p):return "Posten nicht mehr besetzt"
	elif not d.get("occupied",false):return "Kein besetztes Feindziel"
	if not host.military.garrisons.has(d.type) or not attacker.tiles[d.p].seen:return "Kein sichtbares besetztes Feindziel"
	for b in battles:
		if int(b.side)==side and int(b.target)==target and b.get("reclaim",false)==reclaim:return "Bereits im Gefecht"
	var path:Array=attacker.army_path(a.p,d.p)
	if path.size()<2:return "Kein begehbarer Weg"
	var amount:int=mini(count,a.garrison.size()) if count>0 else a.garrison.size()
	var units:Array=a.garrison.slice(0,amount)
	a.garrison=a.garrison.slice(amount)
	a.occupied=not a.garrison.is_empty()
	battles.append({"id":next_battle,"side":side,"reclaim":reclaim,"source":source,"target":target,"path":path,"distance":0.0,"duel":0.0,"units":units,"state":"march"})
	next_battle+=1;attacker.update_fog();defender.update_fog()
	return ""

func battle_host(b):
	return human if (b.side==2)!=b.get("reclaim",false) else ai

func defenders(b):
	var post=battle_host(b).buildings.get(b.target,{})
	if b.get("reclaim",false):
		return (ai if b.side==1 else human).enemy_posts.get(post.get("p"),{}).get("garrison",[])
	return post.get("garrison",[])

func advance_battles(dt:float):
	for b in battles.duplicate():
		var attacker=human if b.side==1 else ai
		var defender=ai if b.side==1 else human
		var host=battle_host(b)
		var reclaim:bool=b.get("reclaim",false)
		if not host.buildings.has(b.target) or host.buildings[b.target].has("fire") or (reclaim and not host.buildings[b.target].get("captured",false)):
			attacker.return_soldiers(b.units)
			battles.erase(b)
			continue
		var target:Dictionary=host.buildings[b.target]
		var guards:Array=defenders(b)
		if b.state=="march":
			b.distance=minf(float(b.path.size()-1),float(b.distance)+dt*float(attacker.military.march_speed))
			if b.distance>=b.path.size()-1:b.state="duel";human.revision+=1;ai.revision+=1
			continue
		var before:int=b.units.size()+guards.size()
		Combat.rounds(attacker.military,b,b.units,guards,power(attacker),power(defender,target),dt)
		if before!=b.units.size()+guards.size():defender.revision+=1
		if guards.is_empty() and not b.units.is_empty():
			if reclaim:
				if defender.enemy_posts.has(target.p):
					var lost:Dictionary=defender.enemy_posts[target.p]
					if lost.has("march_unit"):defender.return_soldiers([lost.march_unit])
					elif lost.has("march_path"):defender.stock.soldier+=1
					defender.enemy_posts.erase(target.p)
				target.erase("guard_goal")
				target.erase("captured")
				var limit=int(attacker.military.garrisons[target.type].capacity)
				target.garrison=b.units.slice(0,limit)
				if b.units.size()>limit:attacker.return_soldiers(b.units.slice(limit))
				target.occupied=true
				events.append({"type":"reclaim","map_x":target.p.x,"map_y":target.p.y,"tick":ai.simulation_ticks,"side":b.side,"target":b.target})
				battles.erase(b)
				attacker.update_fog()
				defender.update_fog()
				attacker.revision+=1
				defender.revision+=1
				continue
			target.occupied=false;target.captured=true
			if target.has("march_path") and not target.march_home:
				target.march_path.reverse()
				target.march_step=target.march_path.size()-1-target.march_step
				target.march_home=true
			var cap_limit:=int(defender.military.garrisons[target.type].capacity)
			var kept_units:Array=b.units.slice(0,cap_limit).duplicate(true)
			if b.units.size()>cap_limit:attacker.return_soldiers(b.units.slice(cap_limit))
			attacker.enemy_posts[target.p]={"p":target.p,"owner":1,"radius":float(defender.military.garrisons[target.type].radius),"garrison":kept_units,"burned":false}
			attacker.secure_post(attacker.enemy_posts[target.p],b.get("path",[]),target)
			defender.cancel_deliveries(target.id)
			var burning:Array=defender.ignite_near(target)
			events.append({"burning":burning,"tick":ai.simulation_ticks,"type":"capture","map_x":target.p.x,"map_y":target.p.y,"side":b.side,"target":b.target})
			battles.erase(b);attacker.update_fog();defender.update_fog()
		elif b.units.is_empty():
			if guards.is_empty():
				if reclaim:
					if defender.enemy_posts.has(target.p):
						var lost_m:Dictionary=defender.enemy_posts[target.p]
						if lost_m.has("march_unit"):defender.return_soldiers([lost_m.march_unit])
						elif lost_m.has("march_path"):defender.stock.soldier+=1
						defender.enemy_posts.erase(target.p)
					target.erase("guard_goal")
					target.erase("captured")
					target.occupied=false
				else:
					target.occupied=false
				attacker.revision+=1
				defender.revision+=1
			events.append({"tick":ai.simulation_ticks,"type":"repelled","map_x":target.p.x,"map_y":target.p.y,"side":b.side,"target":b.target})
			battles.erase(b);attacker.update_fog();defender.update_fog()
		elif before!=b.units.size()+guards.size():human.revision+=1

func state()->Dictionary:
	if not active:return {}
	return {"island":island.state_dict() if island!=null else {},"island_until":island_until,"difficulty":difficulty,"settings":settings,"base_settings":base_settings,"endless_tier":endless_tier,"sim":ai.state_dict(),"since_plan":since_plan,"since_attack":since_attack,"decisions":decisions,"events":events,"battles":battles,"next_battle":next_battle}

func restore(player,data:Dictionary)->bool:
	if data.is_empty():return false
	human=player;config=JSON.parse_string(FileAccess.get_file_as_string("res://DATADAV/ai.json"));difficulty=data.difficulty;settings=data.get("settings",config.difficulties[difficulty]).duplicate(true);base_settings=data.get("base_settings",config.difficulties[difficulty]).duplicate(true);endless_tier=int(data.get("endless_tier",0))
	ai=Sim.new()
	if not ai.load_state(data.sim):return false
	island=null
	island_planner=null
	island_until=int(data.get("island_until",0))
	if not data.get("island",{}).is_empty():
		island=Sim.new()
		if not island.load_state(data.island):return false
		set_island_planner()
	human.rival_ref=weakref(ai);ai.rival_ref=weakref(human)
	since_plan=data.since_plan;since_attack=data.since_attack;decisions=data.decisions;events=data.events;battles=data.battles;next_battle=data.next_battle
	active=true;last_ai_revision=-1;last_human_revision=-1;last_ai_claim_hash=0;last_human_claim_hash=0
	return true

func balance_production():
	# Same legal production rule; owner may suspend a workshop to ease transport,
	# keeping all admitted/pending parcels real. Resume when stock is needed.
	var caps:Dictionary={"wood":12,"boards":20,"stone":20,"grain":14,"water":12,"fish":12,"flour":8,"bread":8,"pretzel":8,"beer":8,"whisky":8,"milk":10,"cheese":8,"clay":15,"brick":12,"wool":8,"sheep":8,"kilt":8,"coal":12,"iron":12,"bars":10,"weapons":5,"shield":5,"coins":4,"gold":8,"granite":6,"soldier":8}
	var reserve=ai.available_reserve()
	for b in ai.buildings.values():
		if b.has("fire") or not b.done or ai.catalogue[b.type].cycle<=0 or ai.catalogue[b.type].output.is_empty():continue
		var enough:=true
		for res in ai.catalogue[b.type].output:
			if (reserve if res=="soldier" else int(ai.stock.get(res,0)))<int(caps.get(res,8)):enough=false
			# Waiting requests already have access to HQ inventory via order().
			# A stalled delivery must not cause unlimited production.
		b.paused=enough

func claim_hash(s)->int:
	var claims:Array=[]
	for b in s.buildings.values():
		if b.get("occupied",false) and s.military.garrisons.has(b.type):claims.append([b.p,b.type])
	for e in s.enemy_posts.values():
		if e.owner==1 and not e.garrison.is_empty():claims.append([e.p,e.radius])
	return hash(claims)

func check_result():
	var rules=preload("res://realms.gd")
	var r=rules.state(human)
	if r.result!="" or r.get("endless",false):return
	var points:=[0,0]
	for event in events:
		if event.type=="capture":points[int(event.side)-1]+=int(human.military.capture_points)
	if maxi(points[0],points[1])<int(human.military.win_points):
		if human.simulation_ticks<int(human.military.deadline_ticks):return
		for i in 2:
			var side=[human,ai][i]
			for b in side.buildings.values():
				if b.occupied and side.military.garrisons.has(b.type):points[i]+=int(human.military.post_points)
	r.final_points=points.duplicate()
	rules.state(ai).final_points=[points[1],points[0]]
	r.result="Unentschieden" if points[0]==points[1] else ("Sieg" if points[0]>points[1] else "Niederlage")
	rules.state(ai).result={"Sieg":"Niederlage","Niederlage":"Sieg","Unentschieden":"Unentschieden"}[r.result]

# An optional independent island economy. It trades by treaty and cannot launch land attacks.
var island
var island_planner
var island_until:=0
func invite_island()->String:
	if not active:return "Nur in einem Gefecht verfügbar"
	if island==null:
		var cultures=["river","alpine","highland"]
		cultures.erase(human.culture)
		cultures.erase(ai.culture)
		island=Sim.new()
		island.setup(cultures.front(),human.seed_value+71,64)
		set_island_planner()
		return "Handelsdelegation eingetroffen. Vier Korn sichern ein Bündnis."
	if human.stock.get("grain",0)<4 or island.stock.get("grain",0)+4>island.storage_limit(1):return "Vier Korn und Lagerraum auf der Insel benötigt"
	if island_until>human.simulation_ticks:return "Bündnis ist aktiv"
	human.stock.grain-=4
	island.stock.grain+=4
	island_until=human.simulation_ticks+3000
	return "Fünf Minuten Bündnis. Die Insel sendet Holz aus ihren Vorräten."
func set_island_planner():
	island_planner=get_script().new()
	island_planner.config=config
	island_planner.settings=config.difficulties.normal
	island_planner.ai=island
func island_tick(dt):
	if human.simulation_ticks%10==0:
		island.tick(dt*10.0)
		if island.simulation_ticks%90==0:
			island_planner.balance_production()
			island_planner.plan()
	var timber:String=human.industry.timber[human.culture]
	if human.simulation_ticks<island_until and human.simulation_ticks%300==0 and human.has_storage(1,timber):
		var src:String=island.industry.timber[island.culture]
		if int(island.stock.get(src,0))>8:
			island.stock[src]=int(island.stock[src])-1
			human.stock[timber]=int(human.stock.get(timber,0))+1
