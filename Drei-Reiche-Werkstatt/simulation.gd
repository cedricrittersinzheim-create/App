extends RefCounted
const Hex=preload("res://hex_grid.gd")
const Realms=preload("res://realms.gd")
const Graph=preload("res://logistics_graph.gd")
var graph=Graph.new()
var logistics:Dictionary={}
var rules:Dictionary={}
var reserved:Dictionary={}
var next_parcel_id:=1
var next_carrier_id:=1
var next_animal_id:=1
var animals_available:=0
var receipts:Dictionary={}
var logistics_revision:=0
var simulation_ticks:=0
var build_rules:Dictionary={}
var construction:Dictionary={}
var industry:Dictionary={}
const Combat=preload("res://combat.gd")
var military:Dictionary={}
var rival_ref:WeakRef
var resource_changes:Dictionary={}
var job_rules:Dictionary={}
var job_claims:Dictionary={}
var culture_profile:Dictionary={}
var transport_priorities:Dictionary={}
var enemy_posts:Dictionary={}
var battles:Array=[]
var battle_history:Array=[]
var next_soldier_id:=1
var next_battle_id:=1
var professions:Dictionary={}
var production_ledger:Dictionary={}
var crew:Dictionary={}
var saplings:Dictionary={}
var stone_reserves:Dictionary={}
var material_ledger:Dictionary={}
var growth_clock:=0.0


var catalogue: Dictionary
var size: int
var culture: String
var seed_value: int
var tiles: Dictionary = {}
var buildings: Dictionary = {}
var flags: Dictionary = {}
var roads: Array = []
var stock: Dictionary = {}
var occupied: Dictionary = {}
var road_cells: Dictionary = {}
var next_id := 2
var hq_flag: Vector2i
var start: Vector2i
var revision := 0
# Visual-only dirty generation; never part of economic decisions or saves.
var terrain_epoch:=0
var decor_epoch:=0
var survey_epoch:=0
const SAVE_VERSION := 59
const MIN_SAVE_VERSION := 58
var saved_extras:Dictionary={}
var ore_types := ["coal","iron","gold","granite","salt","gemstone"]
var directions := Hex.DIRS

var completions:Array=[]
func setup(c: String, s: int, n: int, origin:=Vector2i(-1,-1)):
	completions.clear()
	set_meta("cycle",false)
	set_meta("winter",false)
	build_rules=JSON.parse_string(FileAccess.get_file_as_string("res://DATADAV/build_classes.json"))
	construction=JSON.parse_string(FileAccess.get_file_as_string("res://DATADAV/construction.json"))
	industry=JSON.parse_string(FileAccess.get_file_as_string("res://DATADAV/industry.json"))
	military=JSON.parse_string(FileAccess.get_file_as_string("res://DATADAV/military.json"))
	job_rules=JSON.parse_string(FileAccess.get_file_as_string("res://DATADAV/jobs.json"))
	catalogue = JSON.parse_string(FileAccess.get_file_as_string("res://catalogue.json"))[c]
	culture = c
	culture_profile=JSON.parse_string(FileAccess.get_file_as_string("res://DATADAV/cultures.json"))[culture]
	logistics=JSON.parse_string(FileAccess.get_file_as_string("res://DATADAV/logistics.json"))
	rules=logistics.cultures[c]
	graph.reset()
	reserved.clear()
	next_parcel_id=1
	next_carrier_id=1
	next_animal_id=1
	animals_available=int(rules.animal_stock)
	receipts.clear()
	logistics_revision=0
	simulation_ticks=0
	crew.clear()
	saplings.clear()
	stone_reserves.clear()
	material_ledger.clear()
	professions.clear()
	production_ledger.clear()
	rival_ref=null
	resource_changes.clear()
	job_claims.clear()
	transport_priorities.clear()
	enemy_posts.clear()
	battles.clear()
	battle_history.clear()
	next_soldier_id=1
	next_battle_id=1
	growth_clock=0.0
	size = n
	seed_value = s
	tiles.clear()
	buildings.clear()
	flags.clear()
	roads.clear()
	road_cells.clear()
	occupied.clear()
	next_id = 2
	start = Vector2i(roundi(n*0.34),roundi(n*0.46))
	if Rect2i(8,8,n-16,n-16).has_point(origin):start=origin
	var rng := RandomNumberGenerator.new()
	rng.seed = s
	var noise := FastNoiseLite.new()
	noise.seed = s
	noise.frequency = 0.045
	for y in range(size):
		for x in range(size):
			var p := Vector2i(x,y)
			var z: float = noise.get_noise_2d(x,y)
			var river := absf(x - (n*0.61+sin(y*0.12)*n*0.1)) < 1.65
			var h := maxf(0,z*4.6)
			var forest := z<0.24 and rng.randf()<0.23
			var ore := ""
			if z>0.23 and rng.randf()<0.19:
				ore = ore_types[rng.randi_range(0,5)]
			if Hex.distance(p,start)<4:
				river = false
				h = 0
				forest = false
				ore = ""
			tiles[p] = {"height":0.0 if river else h,"water":river,"trees":2 if forest and not river else 0,"rock":z>0.18 and not river,"ore":ore if not river else "","reserve":int(industry.ore_deposit) if ore!="" else 0,"known":false,"seen":false}
	# A starter resource belt; deterministic and culture independent.
	for q in cells(start+Vector2i(5,2),Vector2i(3,3)):
		tiles[q].water=true
		tiles[q].height=0.0
		tiles[q].trees=0
		tiles[q].ore=""
	for i in range(6):
		var p := start+Vector2i(i*2-4,-6)
		tiles[p].ore = ore_types[i]
		tiles[p].reserve = int(industry.ore_deposit)
		tiles[p].water = false
		tiles[p].trees = 0
		tiles[p].rock = true
		for q in Hex.range_cells(p,1):
			if tiles.has(q) and not tiles[q].water:tiles[q].height=minf(float(tiles[q].height),.35)
	for p in [start+Vector2i(-5,0),start+Vector2i(-5,1),start+Vector2i(5,0)]:
		tiles[p].trees = 4
		tiles[p].water = false
	for p in [start+Vector2i(6,0),start+Vector2i(6,1)]:
		tiles[p].rock = true
		tiles[p].water = false
	for q in tiles:
		if tiles[q].rock and tiles[q].ore=="":stone_reserves[q]=int(construction.quarry.capacity)
	stock=industry.start.duplicate()
	stock.merge(industry.regional.get(c,{}),true)
	for key in stock:stock[key]=int(stock[key])
	stock.soldier=int(military.starting_veterans)
	for tool in industry.starter_tools:stock[tool]=int(industry.starter_tools[tool])
	var b := {"id":1,"type":"hq","p":start,"rot":0,"size":Vector2i(2,2),"flag":start+Vector2i(0,2),"done":true,"stock":{},"requested":{},"progress":0.0,"occupied":false,"pending":{}}
	hq_flag = b.flag
	buildings[1] = b
	for p in building_cells(b): occupied[p] = 1
	spawn_enemy_posts()
	update_fog()
	var placed_hq_flag:=add_flag(hq_flag)
	assert(placed_hq_flag)
	revision += 1

func cells(p: Vector2i, sz: Vector2i) -> Array:
	var result := []
	for y in range(sz.y):
		for x in range(sz.x): result.append(p+Vector2i(x,y))
	return result

func under_hq(p:Vector2i)->bool:
	return Hex.distance(p,start)<=int(military.hq_radius)

func ignite_near(post:Dictionary)->Array:
	var burning:Array=[]
	var radius:float=military.garrisons[post.type].radius
	for site in buildings.values():
		if site.id==1 or site.id==post.id or site.get("captured",false) or site.has("fire"):continue
		if Hex.distance(site.p,post.p)>=radius or under_hq(site.p):continue
		dismantle(site.id,true,true)
		burning.append(site.id)
	return burning

func rescue_cost(site:Dictionary)->Dictionary:
	if not site.has("fire") or not catalogue.has(site.type) or not site.done:return {}
	return military.rescue[build_class(site.type)]

func rescue(id:int)->String:
	var old=rival()
	if old==null or not old.buildings.has(id):return "Nicht mehr verfügbar"
	var site:Dictionary=old.buildings[id]
	var cost:=rescue_cost(site)
	if cost.is_empty():return "Kein passender Bauplan oder unfertiger Bau"
	for item in cost:
		if stock.get(item,0)<cost[item]:return "Baumaterial fehlt"
	var plan:Dictionary={}
	var old_cells:Array=old.building_cells(site)
	var private_flag:bool=not site.get("existing_flag",false) and old.graph.adjacency.get(site.flag,[]).size()<=1
	# Keep exactly the occupied footprint. A through road may require the opposite entrance.
	for anchor in old_cells:
		for turn in 6:
			var rot:int=(site.rot+turn)%6
			var fp:=footprint(site.type,anchor,rot)
			if not fp.cells.all(func(p):return old_cells.has(p)):continue
			if fp.flag==site.flag and private_flag:
				plan={"p":anchor,"rot":rot}
				break
			if flag_reason(fp.flag,true)=="" and not road_cells.has(fp.flag) and not flags.has(fp.flag):
				plan={"p":anchor,"rot":rot}
				break
		if not plan.is_empty():break
	if plan.is_empty():return "Kein freier Eingang am eigenen Wegenetz"
	old.dismantle(id,true)
	for item in cost:stock[item]-=int(cost[item])
	var flag:Vector2i=footprint(site.type,plan.p,plan.rot).flag
	flags[flag]=[]
	reserved[flag]=0
	var new_id:=register_site(site.type,plan.p,plan.rot)
	var fresh:Dictionary=buildings[new_id]
	fresh.done=true
	fresh.existing_flag=false
	if military.garrisons.has(site.type):fresh.garrison=[]
	for point in old_cells+[flag]:tiles[point].seen=true
	update_fog()
	return "Gebäude gerettet"

func own_claim(p:Vector2i)->float:
	var strength:=maxf(0.,float(military.hq_radius)+1.-float(Hex.distance(p,start)))
	if buildings.has(1) and buildings[1].has("realm"):
		for outpost in buildings[1].realm.settlements:strength=maxf(strength,5.-float(Hex.distance(p,outpost)))
	for b in buildings.values():
		if b.get("occupied",false) and military.garrisons.has(b.type):
			strength=maxf(strength,float(military.garrisons[b.type].radius)-float(Hex.distance(p,b.p)))
	for e in enemy_posts.values():
		if int(e.owner)==1 and not e.garrison.is_empty() and not e.get("burned",false):
			strength=maxf(strength,float(e.radius)-float(Hex.distance(p,e.p)))
	return strength

func rival():
	return rival_ref.get_ref() if rival_ref!=null else null

func foreign_occupied(p:Vector2i)->bool:
	var other=rival()
	return other!=null and (other.occupied.has(p) or other.flags.has(p) or other.road_cells.has(p) or other.enemy_posts.has(p))

func secure_post(post:Dictionary,path:Array,site:Dictionary={}):
	# A corridor belongs to the occupation, so recapture removes it automatically.
	var claim:Dictionary={}
	for p in path:claim[p]=true
	if not site.is_empty():
		for p in building_cells(site):claim[p]=true
		claim[site.flag]=true
		post.scout=site.type=="scouttower"
		post.capacity=int(military.garrisons[site.type].capacity)
	post.approach=claim

func occupation_at(p:Vector2i)->int:
	var result=0
	for post in enemy_posts.values():
		if post.owner!=1 or post.garrison.is_empty() or post.get("burned",false):continue
		if post.p==p:return 2
		if post.get("approach",{}).has(p):result=1
	return result

func territory(p:Vector2i)->int:
	if not tiles.has(p):return 0
	var opponent=rival()
	# Headquarters themselves cannot change hands, even on overlapping routes.
	if occupied.get(p,-1)==1 or p==start:return 1
	if opponent!=null and (opponent.occupied.get(p,-1)==1 or p==opponent.start):return 2
	var held=occupation_at(p)
	var hostile_hold:int=opponent.occupation_at(p) if opponent!=null else 0
	if held!=hostile_hold:return 1 if held>hostile_hold else 2
	if under_hq(p):return 1
	if opponent!=null and opponent.under_hq(p):return 2
	var strength:=own_claim(p)
	var faction:=1 if strength>0 else 0
	var other=rival()
	if other!=null:
		var hostile:float=other.own_claim(p)
		if hostile>strength:return 2
		if hostile==strength and hostile>0:
			# Stable tie-break independent of which owner calls this function.
			return 1 if start.x<other.start.x or (start.x==other.start.x and start.y<other.start.y) else 2
	for e in enemy_posts.values():
		if e.get("burned",false) or e.garrison.is_empty() or int(e.owner)==1:continue
		var score:=float(e.radius)-float(Hex.distance(p,e.p))
		if score>strength:strength=score;faction=int(e.owner)
	return faction

func owned(p:Vector2i)->bool:return territory(p)==1

func claim_candidates(side:int)->Dictionary:
	# Positive claims exist only inside these finite rings. Exact territory() still
	# resolves overlaps/ties, so no change to rules or border geometry.
	var result:Dictionary={}
	for p in Hex.range_cells(start,int(military.hq_radius)):
		if side==1 and tiles.has(p):result[p]=true
	if side==1:
		if buildings.has(1) and buildings[1].has("realm"):
			for outpost in buildings[1].realm.settlements:
				for cell in Hex.range_cells(outpost,4):
					if tiles.has(cell):result[cell]=true
		for b in buildings.values():
			if b.get("occupied",false) and military.garrisons.has(b.type):
				for p in Hex.range_cells(b.p,ceili(float(military.garrisons[b.type].radius))-1):
					if tiles.has(p):result[p]=true
	elif rival()!=null:
		for p in rival().claim_candidates(1):result[p]=true
	for e in enemy_posts.values():
		if int(e.owner)==side and not e.garrison.is_empty() and not e.get("burned",false):
			result[e.p]=true
			for cell in e.get("approach",{}):result[cell]=true
			for p in Hex.range_cells(e.p,ceili(float(e.radius))-1):
				if tiles.has(p):result[p]=true
	return result

func border_segments(side:int=1,seen_only:bool=false)->Array:
	var result:Array=[]
	for p in claim_candidates(side):
		if territory(p)!=side or (seen_only and not tiles[p].seen):continue
		for i in range(6):
			if territory(p+directions[i])!=side:
				result.append([Hex.corner_world(p,i-1),Hex.corner_world(p,i)])
	return result

func update_fog():
	terrain_epoch+=1
	for p in Hex.range_cells(start,13):
		if tiles.has(p):tiles[p].seen=true
	for p in claim_candidates(1):
		if owned(p):tiles[p].seen=true
	for post in enemy_posts.values():
		if post.owner!=1 or post.garrison.is_empty() or post.get("burned",false):continue
		for p in Hex.range_cells(post.p,15 if post.get("scout",false) else 10):
			if tiles.has(p):tiles[p].seen=true
	for b in buildings.values():
		if b.occupied and b.type in ["tower","guardhut","fortress","scouttower"]:
			for p in Hex.range_cells(b.p,15 if b.type=="scouttower" else 10):
				if tiles.has(p):tiles[p].seen=true
	revision += 1

func footprint(type:String,p:Vector2i,rot:int)->Dictionary:
	var raw:Array=catalogue[type].size
	var sz:=Vector2i(int(raw[0]),int(raw[1]))
	var hexes:Array=[]
	for q in cells(Vector2i.ZERO,sz):hexes.append(p+Hex.rotate(q,rot))
	return {"size":sz,"flag":p+Hex.rotate(Vector2i(0,sz.y),rot),"cells":hexes}

func building_cells(b:Dictionary)->Array:
	return footprint(b.type,b.p,b.rot).cells

func build_class(type:String)->String:
	if type=="flag":return "flag"
	if mine_ore(type)!="":return "mine"
	var raw:Array=catalogue[type].size
	var n:int=int(raw[0])*int(raw[1])
	return "small" if n==1 else ("medium" if n<=2 else "large")

func slope(p:Vector2i)->float:
	var high:=0.
	if not tiles.has(p):return INF
	for d in directions:
		var q:Vector2i=p+d
		if tiles.has(q) and not tiles[q].water:high=maxf(high,absf(float(tiles[p].height)-float(tiles[q].height)))
	return high

func suitability(type:String,p:Vector2i,rot:int)->Dictionary:
	var reason:=flag_reason(p) if type=="flag" else placement(type,p,rot)
	return {"class":build_class(type) if catalogue.has(type) or type=="flag" else "unknown","valid":reason=="","reason":reason}

func mine_ore(type: String) -> String:
	return {"coal":"coal","iron":"iron","gold":"gold","graniteMine":"granite","saltMine":"salt","gemMine":"gemstone"}.get(type,"")

func near_kind(p: Vector2i,k: String,r: int) -> Vector2i:
	for q in Hex.range_cells(p,r):
		if not tiles.has(q) or occupied.has(q) or foreign_occupied(q) or (rival()!=null and territory(q)==2): continue
		if (k=="trees" and tiles[q].trees>0) or (k=="rock" and tiles[q].rock) or (k=="water" and tiles[q].water): return q
	return Vector2i(-1,-1)

func placement(type: String,p: Vector2i,rot: int) -> String:
	if not catalogue.has(type) or type=="hq" or not catalogue[type].enabled: return "Noch nicht verfügbar"
	var fp := footprint(type,p,rot)
	var points: Array = fp.cells.duplicate()
	points.append(fp.flag)
	var low := 999.0
	var high := -999.0
	for q in points:
		if not tiles.has(q) or not owned(q) or not tiles[q].seen: return "Außerhalb des erschlossenen Besitzes"
		if tiles[q].water: return "Wasser"
		if occupied.has(q) or (q!=fp.flag and (road_cells.has(q) or flags.has(q))) or enemy_posts.has(q) or foreign_occupied(q) or job_claims.has(q) or (rival()!=null and rival().job_claims.has(q)): return "Belegt"
		if tiles[q].trees>0: return "Wald versperrt Grundriss"
		if tiles[q].ore!="" and (q!=p or mine_ore(type)!=tiles[q].ore): return "Felsgrund: Bauplatz für Bergwerk reserviert"
		low = minf(low,tiles[q].height)
		high = maxf(high,tiles[q].height)
	if type in ["port","shipyard"] and Realms.harbor(self,fp.cells).x<0:return "Ein Feld muss ans Wasser grenzen"
	var kind:=build_class(type)
	var rule:Dictionary=build_rules[kind]
	if high-low>float(rule.max_relief):return "Höhenunterschied zu groß (%s)"%kind
	for q in fp.cells:
		if slope(q)>float(rule.max_slope):return "Hang zu steil (%s)"%kind
	if slope(fp.flag)>float(build_rules.flag.max_slope):return "Eingang zu steil"
	if flags.has(fp.flag) and buildings.values().any(func(site):return site.flag==fp.flag):return "Fahne gehört bereits einem Gebäude"
	var entrance_issue:="" if flags.has(fp.flag) else flag_reason(fp.flag,true)
	if entrance_issue!="":return entrance_issue
	var ore := mine_ore(type)
	if ore!="" and (tiles[p].ore!=ore or not tiles[p].known): return "Passendes erkundetes Vorkommen benötigt"
	if type=="wood" and near_kind(p,"trees",4).x<0: return "Kein Wald in der Nähe"
	if type=="quarry" and near_kind(p,"rock",4).x<0: return "Keine Felsen in der Nähe"
	if type in ["fish","irrigation","clay"] and near_kind(p,"water",5).x<0: return "Kein Wasser in der Nähe"
	return ""

func place(type: String,p: Vector2i,rot: int) -> int:
	if placement(type,p,rot)!="": return -1
	return register_site(type,p,rot)

func register_site(type:String,p:Vector2i,rot:int)->int:
	var fp := footprint(type,p,rot)
	var split:=road_cells.has(fp.flag)
	var existing:=flags.has(fp.flag)
	if not existing and not add_flag(fp.flag,true):return -1
	var id := next_id
	next_id+=1
	buildings[id] = {"id":id,"type":type,"p":p,"rot":rot,"size":fp.size,"flag":fp.flag,"done":false,"stock":{},"requested":{},"progress":0.0,"occupied":false,"pending":{},"phase":0,"phase_paid":false,"build_spent":{},"builder":0}
	for q in fp.cells: occupied[q]=id
	buildings[id].existing_flag=existing
	buildings[id].split_entrance=split
	revision+=1
	return id

func flag_reason(p:Vector2i,entrance:bool=false)->String:
	if not tiles.has(p) or not owned(p) or not tiles[p].seen:return "Außerhalb des erschlossenen Besitzes"
	if road_cells.has(p):return ""
	if not entrance:
		for d in Hex.DIRS:
			if flags.has(p+d):return "Mindestens ein freier Wegpunkt zwischen Fahnen"
	if tiles[p].water:return "Wasser"
	if occupied.has(p) or flags.has(p) or foreign_occupied(p) or job_claims.has(p) or (rival()!=null and rival().job_claims.has(p)):return "Belegt"
	if tiles[p].trees>0:return "Wald"
	if tiles[p].ore!="":return "Erzfeld reserviert"
	if slope(p)>float(build_rules.flag.max_slope):return "Hang zu steil (flag)"
	return ""

func add_flag(p:Vector2i,entrance:bool=false)->bool:
	if flag_reason(p,entrance)!="":return false
	if road_cells.has(p):return split_road(p)
	flags[p]=[]
	reserved[p]=0
	decor_epoch+=1
	revision+=1
	return true

func connect_road(path: Array) -> bool:
	if path.size()<2 or not flags.has(path.front()) or not flags.has(path.back()) or path.front()==path.back(): return false
	for road in roads:
		if road.path==path or (road.a==path.back() and road.b==path.front() and path.size()==2 and road.path.size()==2):return false
	var seen := {}
	for i in range(1,path.size()):
		var p: Vector2i = path[i]
		if not tiles.has(p) or Hex.distance(p,path[i-1])!=1 or seen.has(p) or p==path.front(): return false
		if not owned(p) or absf(float(tiles[p].height)-float(tiles[path[i-1]].height))>float(build_rules.road.max_slope) or tiles[p].water or tiles[p].trees>0 or tiles[p].ore!="" or occupied.has(p) or road_cells.has(p) or foreign_occupied(p) or job_claims.has(p) or (rival()!=null and rival().job_claims.has(p)): return false
		if i<path.size()-1 and flags.has(p): return false
		seen[p] = true
	for i in range(1,path.size()-1): road_cells[path[i]]=roads.size()
	roads.append(new_road(path))
	graph.add_edge(roads.size()-1,roads.back())
	decor_epoch+=1
	logistics_revision+=1
	revision+=1
	return true

func new_road(path: Array) -> Dictionary:
	var id:=next_carrier_id
	next_carrier_id+=1
	return {"path":path.duplicate(),"a":path.front(),"b":path.back(),"t":0.0,"dir":1,"cargo":[],"uses":0,"paved":false,"carrier_id":id,"animal_id":0,"state":"idle","wait_reason":""}

func destination(parcel: Dictionary) -> Vector2i:
	return parcel.dest

func reroute_cargo(r: Dictionary,index: int):
	var endpoint: Vector2i=r.b if r.dir>0 else r.a
	for parcel in r.cargo:
		var plan: Array=route(endpoint,destination(parcel))
		plan.push_front(index)
		parcel.path=plan

func split_road(p: Vector2i) -> bool:
	if not road_cells.has(p) or flags.has(p):return false
	var index: int=road_cells[p]
	var old: Dictionary=roads[index]
	var cut: int=old.path.find(p)
	if cut<=0 or cut>=old.path.size()-1:return false
	var last: int=old.path.size()-1
	var old_pos: float=old.t*last
	var left: Dictionary=new_road(old.path.slice(0,cut+1))
	var right: Dictionary=new_road(old.path.slice(cut))
	for half in [left,right]:
		half.paved=old.paved
		half.uses=old.uses
	var old_on_left: bool=old_pos<cut or (is_equal_approx(old_pos,float(cut)) and old.dir<0)
	# Only cancel the exchange if the new, empty stop lies ahead.
	# Behind the carrier, the new stop instead owns the return vacancy.
	if old_on_left==(old.dir>0):
		for parcel in old.cargo:parcel.erase("exchange")
	if old_on_left:
		left.t=clampf(old_pos/cut,0,1)
		left.dir=old.dir
		left.cargo=old.cargo
		left.carrier_id=old.carrier_id
		left.animal_id=old.animal_id
		left.state=old.state if old.state!="waiting_arrival" else "moving"
		right.t=0.0
		right.dir=1
	else:
		right.t=clampf((old_pos-cut)/(last-cut),0,1)
		right.dir=old.dir
		right.cargo=old.cargo
		right.carrier_id=old.carrier_id
		right.animal_id=old.animal_id
		right.state=old.state if old.state!="waiting_arrival" else "moving"
		left.t=1.0
		left.dir=-1
	if old.has("approach"):
		var assigned:Dictionary=left if old_on_left else right
		assigned.approach=old.approach
		assigned.walked=old.walked
		assigned.wait_reason=old.wait_reason
	var right_id: int=roads.size()
	roads[index]=left
	roads.append(right)
	flags[p]=[]
	reserved[p]=0
	road_cells.erase(p)
	for i in range(1,left.path.size()-1):road_cells[left.path[i]]=index
	for i in range(1,right.path.size()-1):road_cells[right.path[i]]=right_id
	graph.rebuild(roads)
	# Recompute future routes, preserve this carrier and every unit exactly where it is.
	refresh_routes()
	rebuild_reservations()
	logistics_revision+=1
	revision+=1
	return true

func rebuild_reservations():
	for flag in flags:reserved[flag]=0
	for r in roads:
		var endpoint:Vector2i=r.b if r.dir>0 else r.a
		for parcel in r.cargo:
			if parcel.get("exchange",false):
				parcel.reserved=r.a if r.dir>0 else r.b
				reserved[parcel.reserved]=int(reserved.get(parcel.reserved,0))+1
				continue
			parcel.reserved=null
			if destination(parcel)!=endpoint:
				reserved[endpoint]=int(reserved.get(endpoint,0))+1
				parcel.reserved=endpoint

func refresh_routes():
	for flag in flags:
		for parcel in flags[flag]:
			parcel.path=route(flag,destination(parcel))
			parcel.route_rev=graph.revision
	for i in range(roads.size()):reroute_cargo(roads[i],i)

func transport_speed(r:Dictionary)->float:
	var speed:float=rules.paved_speed if r.paved else rules.dirt_speed
	return speed*float(rules.animal_speed_factor) if int(r.animal_id)>0 else speed

func transport_capacity(r:Dictionary)->int:
	return int(rules.animal_capacity) if int(r.animal_id)>0 else int(logistics.normal_capacity)

func edge_cost(r:Dictionary)->float:
	return float(r.path.size()-1)/transport_speed(r)/transport_capacity(r)

func route(a:Vector2i,b:Vector2i)->Array:
	var heuristic:=1./(maxf(float(rules.dirt_speed),float(rules.paved_speed))*maxi(int(rules.animal_capacity),1))
	return graph.path(a,b,roads,edge_cost,heuristic,int(logistics.route_cache_limit))

func flag_capacity()->int:return int(logistics.flag_capacity)
func flag_used(p:Vector2i)->int:return flags[p].size()+int(reserved.get(p,0))
func flag_status(p:Vector2i)->Dictionary:
	return {"waiting":flags[p].size(),"reserved":int(reserved.get(p,0)),"capacity":flag_capacity(),"full":flag_used(p)>=flag_capacity()}

func shipment(a:Vector2i,b:Vector2i,res:String,n:int,target:int)->int:
	if not flags.has(a) or not flags.has(b) or n<=0:return 0
	if target==1 and b!=hq_flag:return 0
	if target!=1 and (not buildings.has(target) or buildings[target].flag!=b):return 0
	var path:=route(a,b)
	if path.is_empty():return 0
	var free:=maxi(0,flag_capacity()-int(logistics.local_ingress_reserve)-flag_used(a))
	var amount:=mini(n,free)
	for i in range(amount):
		flags[a].append({"id":next_parcel_id,"res":res,"n":1,"target":target,"dest":b,"path":path.duplicate(),"route_rev":graph.revision,"reserved":null})
		next_parcel_id+=1
	if amount>0:logistics_revision+=1
	return amount

func order(b:Dictionary,res:String,n:int):
	var have:=int(b.stock.get(res,0))+int(b.requested.get(res,0))
	var missing:=maxi(0,mini(n,storage_limit(int(b.id)))-have)
	if missing>0 and res in ["boards","stone"]:
		var local:=Realms.supply(self,b,res,missing)
		if local>0:
			b.requested[res]=int(b.requested.get(res,0))+local
			missing-=local
	var amount:=mini(missing,int(stock.get(res,0)))
	var sent:=shipment(hq_flag,b.flag,res,amount,b.id) if amount>0 else 0
	if sent>0:
		stock[res]-=sent
		b.requested[res]=int(b.requested.get(res,0))+sent
	if not b.has("waiting"):b.waiting={}
	if missing>sent:b.waiting[res]=missing-sent
	else:b.waiting.erase(res)

func transfer(p:Vector2i,e:int,parcel:Dictionary)->bool:
	# A final destination consumes the unit from the carrier directly into its existing inventory.
	# A transshipment needs a real buffer slot; reservation guarantees this under normal operation.
	var final:bool=destination(parcel)==p
	if final and receipts.has(parcel.id):return false
	if final and not has_storage(int(parcel.target),str(parcel.res)):return false
	if not final and flags[p].size()>=flag_capacity():return false
	if parcel.reserved!=null:
		var q:Vector2i=parcel.reserved
		reserved[q]=maxi(0,int(reserved.get(q,0))-1)
		parcel.reserved=null
	if not final:
		parcel.path=route(p,destination(parcel))
		parcel.route_rev=graph.revision
		flags[p].append(parcel)
	elif parcel.target==1:
		stock[parcel.res]=int(stock.get(parcel.res,0))+1
		if parcel.res=="ox":stock.ox-=1;animals_available+=1
		receipts[parcel.id]={"flag":p,"res":parcel.res,"target":parcel.target,"tick":simulation_ticks}
	elif buildings.has(parcel.target):
		var b:Dictionary=buildings[parcel.target]
		b.stock[parcel.res]=int(b.stock.get(parcel.res,0))+1
		if not b.done:revision+=1
		b.requested[parcel.res]=maxi(0,int(b.requested.get(parcel.res,0))-1)
		receipts[parcel.id]={"flag":p,"res":parcel.res,"target":parcel.target,"tick":simulation_ticks}
	else:return false
	logistics_revision+=1
	return true

func ensure_route(parcel:Dictionary,p:Vector2i):
	if int(parcel.route_rev)!=graph.revision:
		parcel.path=route(p,destination(parcel))
		parcel.route_rev=graph.revision

func eligible(p:Vector2i,e:int)->Array:
	var result:Array=[]
	for parcel in flags[p]:
		ensure_route(parcel,p)
		if not parcel.path.is_empty() and parcel.path.front()==e:result.append(parcel)
	if not transport_priorities.is_empty():
		var decorated:Array=[]
		for i in range(result.size()):decorated.append({"parcel":result[i],"index":i})
		decorated.sort_custom(func(a,b):
			var ap:=int(transport_priorities.get(a.parcel.res,0));var bp:=int(transport_priorities.get(b.parcel.res,0))
			return a.index<b.index if ap==bp else ap>bp)
		result=decorated.map(func(x):return x.parcel)
	return result

func pickup(r:Dictionary,p:Vector2i,e:int)->bool:
	var endpoint:Vector2i=r.b if p==r.a else r.a
	var blocked:=false
	for parcel in eligible(p,e):
		if r.cargo.size()>=transport_capacity(r):break
		if destination(parcel)!=endpoint:
			if flag_used(endpoint)>=flag_capacity():
				blocked=true;continue
			reserved[endpoint]=int(reserved.get(endpoint,0))+1
			parcel.reserved=endpoint
		r.cargo.append(parcel)
		flags[p].erase(parcel)
		logistics_revision+=1
	# Two saturated queues can trade slots. Reserve the source vacancy until
	# the carrier physically reaches the other end and takes its return load.
	if blocked and r.cargo.is_empty() and flag_used(p)>=flag_capacity() and not eligible(endpoint,e).is_empty():
		var outbound:Dictionary=eligible(p,e).front()
		flags[p].erase(outbound)
		outbound.reserved=p
		outbound.exchange=true
		reserved[p]=int(reserved.get(p,0))+1
		r.cargo.append(outbound)
		logistics_revision+=1
		blocked=false
	r.wait_reason="Zielflagge voll" if blocked else ""
	return blocked

func update_upgrades(r:Dictionary):
	if r.get("ferry",false):return
	var changed:=false
	if bool(rules.can_pave) and not r.paved and r.uses>=int(rules.pave_units):
		r.paved=true;changed=true
	if r.animal_id==0 and animals_available>0 and r.uses>=int(rules.animal_units):
		r.animal_id=next_animal_id
		next_animal_id+=1
		animals_available-=1
		changed=true
	if changed:
		graph.invalidate()
		logistics_revision+=1
		revision+=1

func arrive(r:Dictionary,i:int):
	var endpoint:Vector2i=r.b if r.dir>0 else r.a
	if r.cargo.size()==1 and r.cargo[0].get("exchange",false):
		var parcel:Dictionary=r.cargo[0]
		var origin:Vector2i=parcel.reserved
		var queue:=eligible(endpoint,i)
		parcel.erase("exchange")
		if not queue.is_empty():
			var returning:Dictionary=queue.front()
			flags[endpoint].erase(returning)
			# transfer releases the vacancy. Reassign it to the return cargo.
			var dropped:=transfer(endpoint,i,parcel)
			if not dropped:
				flags[endpoint].push_front(returning)
				parcel.exchange=true
				return
			if destination(returning)!=origin:
				returning.reserved=origin
				reserved[origin]+=1
			r.cargo=[returning]
			r.uses+=1
			r.state="moving"
			r.dir=-r.dir
			return
		# A route change may have redirected the return load. Take our
		# parcel back into the reserved slot instead of overflowing the flag.
		r.dir=-r.dir
		r.state="moving"
		return
	var remaining:Array=[]
	for parcel in r.cargo:
		if transfer(endpoint,i,parcel):r.uses+=1
		else:remaining.append(parcel)
	r.cargo=remaining
	if not remaining.is_empty():
		r.state="waiting_arrival";r.wait_reason="Ziellager oder Zielflagge voll";return
	update_upgrades(r)
	r.dir=-r.dir
	r.state="idle"
	r.wait_reason=""

func advance_road(r:Dictionary,i:int,dt:float):
	if r.has("approach"):
		if r.approach.is_empty():return
		r.walked+=dt*float(rules.dirt_speed)
		if r.walked<r.approach.size()-1:return
		r.erase("walked")
		r.erase("approach")
		r.wait_reason=""
		return
	if r.state=="waiting_arrival":
		arrive(r,i)
		if r.state=="waiting_arrival":return
	if r.state in ["idle","waiting_departure"]:
		var here:Vector2i=r.a if r.dir>0 else r.b
		var other:Vector2i=r.b if r.dir>0 else r.a
		var was_blocked:=pickup(r,here,i)
		if r.cargo.is_empty():
			if was_blocked:
				# If another queued unit can use the empty return carrier, allow that trip.
				if eligible(other,i).is_empty():
					r.state="waiting_departure";return
			elif eligible(other,i).is_empty():
				r.state="idle";return
		r.state="moving"
		r.wait_reason=""
	r.t+=dt*r.dir*transport_speed(r)/float(r.path.size()-1)
	if r.t>=1. or r.t<=0.:
		r.t=clampf(r.t,0.,1.)
		arrive(r,i)

func tick(dt:float):
	simulation_ticks+=1
	if simulation_ticks%10==0:Realms.tick(self)
	advance_battles(dt)
	for post in enemy_posts.values():
		if post.owner!=1 or not post.has("guard_goal"):continue
		advance_march(post,dt)
		if post.garrison.size()!=guard_goal(post) and not post.has("march_path") and simulation_ticks%10==0:
			adjust_strength(post)
	growth_clock+=dt
	if get_meta("cycle",false):
		var season:=float(industry.season_seconds)
		var snow:=fmod(growth_clock,season*2.)>=season
		if snow!=get_meta("winter",false):
			set_meta("winter",snow)
			terrain_epoch+=1
			revision+=1
	for p in saplings.keys():
		if float(saplings[p])<=growth_clock:
			if tiles.has(p) and not tiles[p].water and not tiles[p].rock and tiles[p].ore=="" and not occupied.has(p) and not road_cells.has(p) and not flags.has(p) and not foreign_occupied(p) and (rival()==null or territory(p)!=2):
				tiles[p].trees+=1
				touch_resource(p)
				revision+=1
			saplings.erase(p)
	for i in range(roads.size()):advance_road(roads[i],i,dt)
	# Offer completed production before consumers draw from HQ.
	for b in buildings.values():
		if b.id==1 or not b.done or b.has("fire") or b.pending.is_empty():continue
		# Finished boards stay with the sawyer until he reaches the flag.
		if b.has("saw_return"):
			b.working=false
			b.saw_return-=dt
			if b.saw_return>0.:continue
			b.erase("saw_return")
		for res in b.pending.keys():
			var sent:=0
			if res=="soldier":
				station_recruits(b,int(b.pending[res]))
				sent=int(b.pending[res])
			else:sent=dispatch_output(b,res,int(b.pending[res]))
			b.pending[res]-=sent
			if int(b.pending[res])<=0:b.pending.erase(res)
	var ids:Array=buildings.keys()
	for offset in range(ids.size()):
		var b:Dictionary=buildings[ids[(simulation_ticks+offset)%ids.size()]]
		if b.id==1:continue
		if b.has("fire"):
			b.fire-=dt
			if b.fire<=.00001:dismantle(b.id,true)
			continue
		var d:Dictionary=catalogue[b.type]
		if not b.done:
			advance_construction(b,dt)
			continue
		advance_march(b,dt)
		if b.has("saw_return"):continue
		if b.has("staff_path"):
			b.staff_step+=dt*float(rules.dirt_speed)
			if b.staff_step<b.staff_path.size()-1:continue
			b.erase("staff_path")
			b.erase("staff_step")
			b.profession_tool=true
			revision+=1
		if b.type=="geo" and not b.occupied:
			if route(b.flag,hq_flag).is_empty() or not assign_profession(b,d):continue
			var survey:=Hex.range_cells(b.p,int(d.radius))
			b.progress+=dt
			while b.progress>=float(d.survey_seconds) and int(b.get("survey_index",0))<survey.size():
				var index:=int(b.get("survey_index",0))
				var p:Vector2i=survey[index]
				if tiles.has(p):
					if not tiles[p].known and tiles[p].ore!="":
						survey_epoch+=1
						revision+=1
					tiles[p].known=true
				b.survey_index=index+1
				b.progress-=float(d.survey_seconds)
			if int(b.get("survey_index",0))>=survey.size():
				b.occupied=true
				b.progress=0
				survey_epoch+=1
				revision+=1
			continue
		if b.type=="barracks" and not b.get("stationed",[]).is_empty():
			dispatch_reserve(b)
			promote(b,b.stationed)
		if military.garrisons.has(b.type):
			if not b.get("captured",false):garrison_tick(b)
			continue
		b.working=false
		if not b.has("job") and at_goal(b,d):continue
		if job_rules.has(b.type):
			advance_job(b,d,dt)
			continue
		if d.cycle<=0 or route(b.flag,hq_flag).is_empty() or b.get("paused",false): continue
		var ore:=mine_ore(b.type)
		if ore!="" and tiles[b.p].reserve<=0:continue
		var ready:=true
		var inputs: Dictionary=d.input.duplicate()
		var using_food_credit:=false
		var consumed_food_item:=""
		if inputs.has("food"):
			inputs.erase("food")
			if int(b.get("food_credit",0))>0:
				using_food_credit=true
			else:
				var food: String="fish"
				var chosen_food:=false
				for source in [b.stock,b.requested,stock]:
					for item in industry.food_preference:
						if int(source.get(item,0))>0:
							food=item
							chosen_food=true
							break
					if chosen_food:break
				inputs[food]=1
				consumed_food_item=food
		for res in inputs:
			order(b,res,int(inputs[res]))
			if int(b.stock.get(res,0))<int(inputs[res]): ready=false
		var tree := near_kind(b.p,"trees",maxi(1,int(d.radius))) if b.type in ["wood","hunter"] else Vector2i(-1,-1)
		var rock:=quarry_target(b.p) if b.type=="quarry" else Vector2i(-1,-1)
		if b.type in ["wood","hunter"] and tree.x<0: ready=false
		if b.type=="quarry" and rock.x<0:ready=false
		if not assign_profession(b,d):ready=false
		if b.type=="fish" and near_kind(b.p,"water",int(d.radius)).x<0:ready=false
		if b.type=="forester" and forest_target(b.p).x<0: ready=false
		if not ready or not b.pending.is_empty(): continue
		var output_units:=0
		for qty in d.output.values():output_units+=int(qty)
		if output_units>int(d.output_storage):continue
		if b.type=="sawmill" and b.progress==0.:
			b.saw_entry=minf(float(industry.sawmill_walk_seconds),float(b.get("saw_entry",0.))+dt)
			if b.saw_entry<industry.sawmill_walk_seconds:continue
			b.erase("saw_entry")
		b.working=true
		var rate:=1.
		var realm_state:=Realms.state(self)
		if realm_state.blessing>simulation_ticks:
			var is_spec:bool=(culture=="river" and b.type in ["farm","well","clay"]) or (culture=="highland" and b.type in ["smith","armory","smelter"]) or (culture=="alpine" and b.type in ["mill","bakery","sawmill"])
			rate=float(realm_state.get("blessing_specialty",1.5)) if is_spec else float(realm_state.get("blessing_power",1.2))
		b.progress+=dt*float(d.productivity)*rate/100.0
		if b.progress>=d.cycle:
			b.progress=0
			if b.type=="sawmill":
				b.working=false
				b.saw_return=float(industry.sawmill_walk_seconds)
			for res in inputs:
				b.stock[res]-=int(inputs[res])
				ledger(b,"input",res,int(inputs[res]))
			if using_food_credit:
				b.food_credit=maxi(0,int(b.get("food_credit",0))-1)
			elif consumed_food_item!="":
				var fv:int=int(industry.get("food_value",{}).get(consumed_food_item,1))
				if fv>1:b.food_credit=int(b.get("food_credit",0))+(fv-1)
			if b.type=="wood": tiles[tree].trees-=1; touch_resource(tree); revision+=1
			if b.type=="quarry":
				stone_reserves[rock]=maxi(0,int(stone_reserves.get(rock,0))-int(d.output.get("stone",1)))
				touch_resource(rock)
				if int(stone_reserves[rock])<=0:stone_reserves.erase(rock);tiles[rock].rock=false; revision+=1
			
			if b.type=="forester":
				var plant:=forest_target(b.p)
				if plant.x>=0:saplings[plant]=growth_clock+float(construction.forestry.growth_seconds);revision+=1
			var outputs:Dictionary=d.output.duplicate()
			if ore!="":
				outputs[ore]=mini(int(outputs.get(ore,0)),int(tiles[b.p].reserve))
				tiles[b.p].reserve-=int(outputs[ore])
				touch_resource(b.p)
			if b.type=="smith":
				# One recipe can create a matching specialist tool instead of a generic builder kit.
				var chosen:=""
				var least:=999999
				for tool in d.tool_choices:
					var available:=int(stock.get(tool,0))
					if available<least:least=available;chosen=tool
				if least<int(industry.tool_floor):outputs={chosen:1}
			for res in outputs:
				if int(outputs[res])<=0:continue
				if res=="soldier":station_recruits(b,int(outputs[res]))
				else:b.pending[res]=int(outputs[res])
				ledger(b,"output",res,int(outputs[res]))

	# Refill only after all regular orders. Keep the HQ flag available for urgent freight.
	if simulation_ticks%10==0:restock_barracks()

func restock_barracks():
	if flag_used(hq_flag)>=flag_capacity()-int(logistics.local_ingress_reserve)-1:return
	var choices:Array=[]
	for b in buildings.values():
		if b.type!="barracks" or not b.done or b.get("paused",false) or b.has("fire"):continue
		var d:Dictionary=catalogue[b.type]
		if at_goal(b,d) or route(hq_flag,b.flag).is_empty():continue
		for res in d.input:
			var have:=int(b.stock.get(res,0))+int(b.requested.get(res,0))
			if have>=storage_limit(b.id) or int(stock.get(res,0))<=0:continue
			if int(stock[res])==1 and buildings.values().any(func(site):return site.id!=b.id and site.done and catalogue[site.type].input.has(res)):continue
			choices.append({"site":b,"res":res,"have":have})
	if choices.is_empty():return
	choices.sort_custom(func(a,b):return a.have<b.have)
	var best:Dictionary=choices[0]
	order(best.site,best.res,best.have+1)

func state_dict(extras:Dictionary={})->Dictionary:
	return {"cycle":get_meta("cycle",false),"winter":get_meta("winter",false),"version":SAVE_VERSION,"culture":culture,"seed":seed_value,"size":size,"tiles":tiles,"buildings":buildings,"flags":flags,"roads":roads,"stock":stock,"occupied":occupied,"road_cells":road_cells,"next_id":next_id,"start":start,"hq_flag":hq_flag,"extras":extras,"reserved":reserved,"next_parcel_id":next_parcel_id,"next_carrier_id":next_carrier_id,"next_animal_id":next_animal_id,"animals_available":animals_available,"receipts":receipts,"simulation_ticks":simulation_ticks,"graph_revision":graph.revision,"crew":crew,"saplings":saplings,"stone_reserves":stone_reserves,"material_ledger":material_ledger,"growth_clock":growth_clock,"professions":professions,"production_ledger":production_ledger,"enemy_posts":enemy_posts,"battles":battles,"battle_history":battle_history,"next_soldier_id":next_soldier_id,"next_battle_id":next_battle_id,"job_claims":job_claims,"transport_priorities":transport_priorities}

func save_game(path:String="user://drei_reiche_m8_visual.save",extras:Dictionary={})->bool:
	var file:=FileAccess.open(path,FileAccess.WRITE)
	if file==null:return false
	file.store_var(state_dict(extras),false)
	return file.get_error()==OK

func load_game(path: String="user://drei_reiche_m8_visual.save") -> bool:
	var file:=FileAccess.open(path,FileAccess.READ)
	if file==null:return false
	var data:Variant=file.get_var(false)
	return load_state(data)

func load_state(data:Variant)->bool:
	completions.clear()
	if not data is Dictionary:return false
	var ver:int=int(data.get("version",-1))
	if ver<MIN_SAVE_VERSION or ver>SAVE_VERSION:return false
	for key in ["culture","seed","size","tiles","buildings","flags","roads","stock","occupied","road_cells","next_id","start","hq_flag","reserved","next_parcel_id","next_carrier_id","next_animal_id","animals_available","receipts","simulation_ticks","graph_revision"]:
		if not data.has(key):return false
	if data.culture not in ["alpine","highland","river"] or data.size not in [64,128,256]:return false
	if not data.tiles is Dictionary or data.tiles.size()!=data.size*data.size:return false
	if not data.buildings is Dictionary or not data.buildings.has(1) or not data.flags is Dictionary or not data.flags.has(data.hq_flag):return false
	data=data.duplicate(true)
	rival_ref=null
	build_rules=JSON.parse_string(FileAccess.get_file_as_string("res://DATADAV/build_classes.json"))
	construction=JSON.parse_string(FileAccess.get_file_as_string("res://DATADAV/construction.json"))
	industry=JSON.parse_string(FileAccess.get_file_as_string("res://DATADAV/industry.json"))
	military=JSON.parse_string(FileAccess.get_file_as_string("res://DATADAV/military.json"))
	job_rules=JSON.parse_string(FileAccess.get_file_as_string("res://DATADAV/jobs.json"))
	catalogue=JSON.parse_string(FileAccess.get_file_as_string("res://catalogue.json"))[data.culture]
	logistics=JSON.parse_string(FileAccess.get_file_as_string("res://DATADAV/logistics.json"))
	rules=logistics.cultures[data.culture]
	culture=data.culture
	culture_profile=JSON.parse_string(FileAccess.get_file_as_string("res://DATADAV/cultures.json"))[culture]
	seed_value=data.seed
	size=data.size
	tiles=data.tiles
	buildings=data.buildings
	flags=data.flags
	roads=data.roads
	stock=data.stock
	occupied=data.occupied
	road_cells=data.road_cells
	set_meta("cycle",bool(data.get("cycle",false)))
	set_meta("winter",bool(data.get("winter",false)))
	next_id=data.next_id
	start=data.start
	hq_flag=data.hq_flag
	saved_extras=data.get("extras",{})
	reserved=data.reserved
	next_parcel_id=data.next_parcel_id
	next_carrier_id=data.next_carrier_id
	next_animal_id=data.next_animal_id
	animals_available=data.animals_available
	receipts=data.receipts
	simulation_ticks=data.simulation_ticks
	crew=data.get("crew",{})
	saplings=data.get("saplings",{})
	stone_reserves=data.get("stone_reserves",{})
	material_ledger=data.get("material_ledger",{})
	growth_clock=float(data.get("growth_clock",0.0))
	professions=data.get("professions",{})
	production_ledger=data.get("production_ledger",{})
	enemy_posts=data.get("enemy_posts",{})
	battles=data.get("battles",[])
	battle_history=data.get("battle_history",[])
	next_soldier_id=int(data.get("next_soldier_id",1))
	next_battle_id=int(data.get("next_battle_id",1))
	job_claims=data.get("job_claims",{})
	transport_priorities=data.get("transport_priorities",{})
	if buildings.has(1) and buildings[1].has("realm"):
		var rm:Dictionary=buildings[1].realm
		if not rm.has("blessing_power"):rm["blessing_power"]=1.2
		if not rm.has("blessing_specialty"):rm["blessing_specialty"]=1.5
		if not rm.has("peace_count"):rm["peace_count"]=0
		if not rm.has("peace_cooldown"):rm["peace_cooldown"]=0
		if not rm.has("monument_stage"):rm["monument_stage"]=0
	graph.reset()
	graph.rebuild(roads)
	graph.revision=int(data.graph_revision)
	logistics_revision+=1
	revision+=1
	return true

func phase_budgets(type:String)->Array:
	var remaining:Dictionary=catalogue[type].cost.duplicate()
	var budgets:Array=[]
	for ph in construction.phases:
		var budget:Dictionary={}
		for res in remaining.keys():
			var n:=int(remaining[res]) if ph.materials is String else mini(int(remaining[res]),ceili(float(catalogue[type].cost[res])*float(ph.materials.get(res,0))))
			if n>0:budget[res]=n
			remaining[res]-=n
		budgets.append(budget)
	return budgets

func has_rafters(b:Dictionary)->bool:
	return not b.done and int(b.get("phase",0))==3 and b.get("phase_paid",false) and float(b.get("progress",0.))>=float(construction.phases[3].seconds)*.5

func phase_name(b:Dictionary)->String:
	if b.done:return "Fertig"
	return str(construction.phases[int(b.get("phase",0))].name)

func advance_construction(b:Dictionary,dt:float):
	if route(hq_flag,b.flag).is_empty():return
	if not b.has("phase"):b.phase=0;b.phase_paid=false;b.build_spent={};b.builder=0
	# Supply all outstanding materials from the first connected tick.
	# build_spent includes the current phase once its payment has been booked.
	var costs:Dictionary=catalogue[b.type].cost
	for res in costs:
		var remaining:=int(costs[res])-int(b.build_spent.get(res,0))
		if remaining>0:order(b,res,remaining)
	if not crew.has(b.id):
		var tool:String=construction.builder_tool
		var amount:=int(construction.tool_count)
		# Older saves can have a construction kit already on its way.
		if int(b.stock.get("tools",0))+int(b.requested.get("tools",0))>0:
			if int(b.stock.get("tools",0))<amount:return
			tool="tools"
			b.stock.tools-=amount
		else:
			if int(stock.get(tool,0))<amount:return
			stock[tool]-=amount
		b.crew_tool=tool
		crew[b.id]=true
		b.builder=b.id
		b.crew_path=walk_from_hq(b.flag)
		b.crew_path.append(b.p)
		b.crew_step=0.
		revision+=1
	if b.has("crew_path"):
		b.crew_step+=dt*float(rules.dirt_speed)
		if b.crew_step<b.crew_path.size()-1:return
		b.erase("crew_path")
		b.erase("crew_step")
		revision+=1
	var phase:int=b.phase
	var budgets:=phase_budgets(b.type)
	var budget:Dictionary=budgets[phase]
	if not b.phase_paid:
		var ready:=true
		for res in budget:
			if int(b.stock.get(res,0))<int(budget[res]):ready=false
		if not ready:return
		for res in budget:
			b.stock[res]-=int(budget[res])
			b.build_spent[res]=int(b.build_spent.get(res,0))+int(budget[res])
			material_ledger[res]=int(material_ledger.get(res,0))+int(budget[res])
		b.phase_paid=true
		if phase==0:grade_site(b)
		revision+=1
	var had_rafters:=has_rafters(b)
	b.progress+=dt
	if had_rafters!=has_rafters(b):revision+=1
	if b.progress<float(construction.phases[phase].seconds):return
	b.progress=0.0
	b.phase+=1
	b.phase_paid=false
	if b.phase>=budgets.size():
		completions.push_front({"cell":b.p,"label":catalogue[b.type].name,"tick":simulation_ticks})
		if completions.size()>3:completions.pop_back()
		b.done=true
		b.builder=0
		crew.erase(b.id)
		# The reusable builder tool returns to the site output and ships physically.
		var tool:String=b.get("crew_tool","tools")
		b.pending[tool]=int(b.pending.get(tool,0))+int(construction.tool_count)
		b.erase("crew_tool")
	revision+=1

func quarry_target(p:Vector2i)->Vector2i:
	for q in Hex.range_cells(p,int(construction.quarry.radius)):
		if not occupied.has(q) and not foreign_occupied(q) and (rival()==null or territory(q)!=2) and int(stone_reserves.get(q,0))>=2:return q
	return Vector2i(-1,-1)

func forest_target(p:Vector2i)->Vector2i:
	for q in Hex.range_cells(p,int(construction.forestry.plant_radius)):
		if tiles.has(q) and not occupied.has(q) and not flags.has(q) and not road_cells.has(q) and not tiles[q].water and tiles[q].ore=="" and tiles[q].trees==0 and not saplings.has(q) and not foreign_occupied(q) and (rival()==null or (territory(q)!=2 and not rival().saplings.has(q))):return q
	return Vector2i(-1,-1)

func grade_site(b:Dictionary):
	# Levelling exclusively interior cells: never touch an entrance, road/water/ore
	# or another footprint, including its directly adjacent triangle corners.
	var points:=building_cells(b)
	var mean:=0.0
	for q in points:mean+=float(tiles[q].height)
	mean/=maxi(1,points.size())
	var changed:=0
	for p in points:
		if tiles[p].ore!="":continue
		var safe:=true
		for d in Hex.DIRS:
			var q:Vector2i=p+d
			if not tiles.has(q) or tiles[q].water or tiles[q].ore!="" or flags.has(q) or road_cells.has(q) or (occupied.has(q) and occupied[q]!=b.id) or foreign_occupied(q):safe=false;break
		if not safe:continue
		var old:=float(tiles[p].height)
		var proposal:=move_toward(old,mean,.12)
		# Do not create a steeper edge than previously existed.
		for d in Hex.DIRS:
			var h:=float(tiles[p+d].height)
			if absf(proposal-h)>maxf(float(build_rules[build_class(b.type)].max_slope),absf(old-h)):safe=false;break
		if safe and not is_equal_approx(proposal,old):tiles[p].height=proposal;touch_resource(p,true,true);changed+=1
	b.graded_cells=changed

func storage_limit(id:int)->int:
	if id==1:return int(industry.hq_storage_per_resource)
	if not buildings.has(id):return 0
	return int(catalogue[buildings[id].type].storage)

func has_storage(id:int,res:String)->bool:
	if id==1:return int(stock.get(res,0))<storage_limit(id)
	return buildings.has(id) and int(buildings[id].stock.get(res,0))<storage_limit(id)

func assign_profession(b:Dictionary,d:Dictionary)->bool:
	if str(d.get("profession",""))=="":return true
	if b.get("profession_tool",false):return true
	if professions.size()>=int(industry.labor_capacity)+int(Realms.state(self).people):return false
	var tool:String=d.tool
	if b.has("staff_path"):return false
	var path:=walk_from_hq(b.flag)
	if path.size()<2:return false
	if int(b.stock.get(tool,0))>0:
		b.stock[tool]-=1
	elif int(b.requested.get(tool,0))>0:return false
	elif int(stock.get(tool,0))>0:stock[tool]-=1
	else:return false
	b.staff_path=path
	b.staff_step=0.
	b.bound_tool=tool
	professions[b.id]={"name":d.profession,"tool":tool}
	revision+=1
	return false

func builder_capacity()->int:
	return crew.size()+int(stock.get(construction.builder_tool,0)/int(construction.tool_count))

func ledger(b:Dictionary,dir:String,res:String,n:int):
	if not production_ledger.has(b.id):production_ledger[b.id]={"input":{},"output":{}}
	var a:Dictionary=production_ledger[b.id][dir]
	a[res]=int(a.get(res,0))+n

func dispatch_output(b:Dictionary,res:String,count:int)->int:
	# Satisfy the next cycle before stocking additional cycles. Route cost
	# includes road upgrades, segment lengths and animal capacity.
	var targets:Array=[]
	for other in buildings.values():
		if other.id==1 or other.id==b.id or other.has("fire") or other.get("captured",false):continue
		if other.done and other.get("paused",false):continue
		var d:Dictionary=catalogue[other.type]
		if other.done and mine_ore(other.type)!="" and tiles[other.p].reserve<=0:continue
		var need:=int(other.get("waiting",{}).get(res,0))
		var capacity:=storage_limit(other.id)
		var committed:=int(other.stock.get(res,0))+int(other.requested.get(res,0))
		var batch:=0
		if not other.done:
			need=maxi(need,int(d.cost.get(res,0))-int(other.get("build_spent",{}).get(res,0))-committed)
		elif not at_goal(other,d):
			batch=int(d.input.get(res,0))
			if d.input.has("food") and res in industry.food_preference:
				var food_count:=0
				for key in industry.food_preference:food_count+=int(other.stock.get(key,0))+int(other.requested.get(key,0))
				need=maxi(0,1-food_count)
		var urgent:=maxi(need,batch-committed)
		var reserve_target:=capacity if other.type=="barracks" and batch>0 else batch*int(logistics.local_cycles)
		var limit:=mini(capacity-committed,maxi(urgent,reserve_target-committed))
		if limit<=0:continue
		var path:=route(b.flag,other.flag)
		if path.is_empty():continue
		var cost:=0.
		for index in path:cost+=edge_cost(roads[index])
		targets.append({"site":other,"cost":cost,"urgent":mini(urgent,limit),"limit":limit})
	targets.sort_custom(func(x,y):return x.site.id<y.site.id if x.cost==y.cost else x.cost<y.cost)
	var total:=0
	for stage in ["urgent","limit"]:
		for item in targets:
			var amount:=mini(count-total,int(item[stage]))
			if amount<=0:continue
			var site:Dictionary=item.site
			var sent:=shipment(b.flag,site.flag,res,amount,site.id)
			if sent<=0:continue
			site.requested[res]=int(site.requested.get(res,0))+sent
			if site.get("waiting",{}).has(res):site.waiting[res]=maxi(0,int(site.waiting[res])-sent)
			item.limit-=sent
			total+=sent
			if total>=count:return total
	return total+shipment(b.flag,hq_flag,res,count-total,1)

func station_recruits(b:Dictionary,count:int):
	if not b.has("stationed"):b.stationed=[]
	for i in count:b.stationed.append(new_soldier())
	revision+=1

func dispatch_reserve(b:Dictionary):
	if b.has("march_path"):return
	var demand:=-int(stock.get("soldier",0))
	for post in buildings.values():
		if post.has("march_path") and post.march_home:demand-=1
		if not post.done or not military.garrisons.has(post.type) or post.get("captured",false) or post.has("fire"):continue
		var vacant:int=guard_goal(post)-post.get("garrison",[]).size()-int(post.has("march_path") and not post.march_home)-int(post.stock.get("soldier",0))-int(post.requested.get("soldier",0))
		if vacant>0 and not route(hq_flag,post.flag).is_empty():demand+=vacant
	for post in enemy_posts.values():
		if post.owner==1 and post.has("guard_goal"):
			demand+=maxi(0,guard_goal(post)-post.garrison.size()-int(post.has("march_path") and not post.march_home))
			if post.get("march_home",false):demand-=1
	if demand>0 and begin_march(b,true):b.march_unit=b.stationed.pop_front()

func new_soldier(rank:int=1)->Dictionary:
	var unit:Dictionary={"id":next_soldier_id,"rank":rank,"hp":int(military.health)}
	next_soldier_id+=1
	return unit

func spawn_enemy_posts():
	for spec in military.enemy_posts:
		var target:=start+Vector2i(int(spec.offset[0]),int(spec.offset[1]))
		for p in Hex.range_cells(target,3):
			if not tiles.has(p) or tiles[p].water or Hex.distance(p,start)<14 or enemy_posts.has(p):continue
			var troops:Array=[]
			for i in range(int(spec.strength)):troops.append(new_soldier())
			enemy_posts[p]={"p":p,"owner":2,"radius":float(spec.radius),"garrison":troops,"burned":false}
			break

func return_soldiers(units:Array):
	if units.is_empty():return
	if not buildings[1].has("veterans"):buildings[1].veterans=[]
	buildings[1].veterans.append_array(units)
	stock.soldier+=units.size()

func clear_march(b:Dictionary):
	for key in ["march_path","march_home","march_step","march_unit"]:b.erase(key)
	revision+=1

func guard_limit(b:Dictionary)->int:
	if b.has("owner"):return int(b.get("capacity",military.garrisons.tower.capacity))
	return int(military.garrisons[b.type].capacity)

func guard_goal(b:Dictionary)->int:
	return int(b.get("guard_goal",b.garrison.size() if b.has("owner") else guard_limit(b)))

func set_guard_goal(b:Dictionary,n:int):
	if b.has("owner"):
		if b.owner!=1 or not enemy_posts.has(b.p):return
	elif not b.done or b.has("fire") or b.get("captured",false) or not military.garrisons.has(b.type):return
	b.guard_goal=clampi(n,1 if b.has("owner") else 0,guard_limit(b))
	if b.has("march_path") and not b.march_home and b.garrison.size()>=b.guard_goal:
		b.march_path.reverse()
		b.march_step=b.march_path.size()-1-b.march_step
		b.march_home=true
	revision+=1

func advance_march(b:Dictionary,dt:float):
	if not b.has("march_path"):return
	b.march_step+=dt*float(rules.dirt_speed)
	if b.march_step<b.march_path.size()-1:return
	if b.march_home:
		if b.has("march_unit"):return_soldiers([b.march_unit])
		else:stock.soldier+=1
	elif b.has("march_unit"):b.garrison.append(b.march_unit)
	elif b.has("owner"):b.garrison.append(new_soldier())
	else:b.stock.soldier=int(b.stock.get("soldier",0))+1
	clear_march(b)

func adjust_strength(b:Dictionary):
	if b.has("march_path"):return
	var missing:int=guard_goal(b)-b.garrison.size()
	if missing<0 and b.has("guard_goal"):
		if begin_march(b,true):b.march_unit=b.garrison.pop_back()
	elif missing>int(b.get("stock",{}).get("soldier",0))+int(b.get("requested",{}).get("soldier",0)) and int(stock.get("soldier",0))>0 and begin_march(b,false):
		stock.soldier-=1
		if not buildings[1].get("veterans",[]).is_empty():b.march_unit=buildings[1].veterans.pop_front()

func begin_march(b:Dictionary,home:bool)->bool:
	if b.has("march_path"):return false
	var path:Array=army_path(hq_flag,b.p) if b.has("owner") else walk_from_hq(b.flag)
	if path.size()<2:return false
	if home:path.reverse()
	b.march_path=path
	b.march_home=home
	b.march_step=0.
	revision+=1
	return true

func garrison_tick(b:Dictionary):
	if b.get("fortifying",false):
		var timber:String=industry.timber[culture]
		var cost:=int(industry.palisade)
		order(b,timber,cost)
		if int(b.stock.get(timber,0))>=cost:
			b.stock[timber]-=cost
			b.fortified=true
			b.fortifying=false
			ledger(b,"input",timber,cost)
			revision+=1
	if not b.has("garrison"):b.garrison=[]
	var before:bool=b.occupied
	adjust_strength(b)
	var missing:int=guard_goal(b)-b.garrison.size()
	if missing>0:
		var arrived:=mini(missing,int(b.stock.get("soldier",0)))
		for i in range(arrived):
			b.stock.soldier-=1
			b.garrison.append(new_soldier())
			revision+=1
	b.occupied=not b.garrison.is_empty()
	if b.occupied!=before:update_fog()
	promote(b,b.garrison)

func promote(b:Dictionary,units:Array):
	if not Realms.state(self).training:return
	for unit in units:
		if int(unit.rank)>=int(military.max_rank):continue
		order(b,"coins",int(military.promotion_cost))
		if int(b.stock.get("coins",0))>=int(military.promotion_cost):
			b.stock.coins-=int(military.promotion_cost)
			unit.rank+=1
			revision+=1
		break

func army_path(a:Vector2i,b:Vector2i)->Array:
	if a==b:return [a]
	if not tiles.has(a) or not tiles.has(b) or tiles[b].water:return []
	var other=rival()
	var other_occ:Dictionary=other.occupied if other!=null else {}
	var has_other:bool=not other_occ.is_empty()
	var heap:Array=[]
	var g:Dictionary={a:0}
	var previous:Dictionary={a:a}
	var serial:=0
	graph.push(heap,[float(Hex.distance(a,b)),serial,a,0])
	while not heap.is_empty():
		var item:Array=graph.pop(heap)
		var p:Vector2i=item[2]
		var cur_g:int=item[3]
		if cur_g>int(g[p]):continue
		if p==b:break
		var ng:int=cur_g+1
		for d in Hex.DIRS:
			var q:Vector2i=p+d
			if not tiles.has(q) or tiles[q].water:continue
			if q!=b and (occupied.has(q) or (has_other and other_occ.has(q))):continue
			if ng>=int(g.get(q,999999)):continue
			g[q]=ng
			previous[q]=p
			serial+=1
			graph.push(heap,[float(ng+Hex.distance(q,b)),serial,q,ng])
	if not previous.has(b):return []
	var path:Array=[b]
	while path.front()!=a:path.push_front(previous[path.front()])
	return path

func attack(source:int,target:Vector2i,number:int=1)->String:
	if not buildings.has(source) or not enemy_posts.has(target):return "Kein gültiges Ziel"
	var b:Dictionary=buildings[source]
	var e:Dictionary=enemy_posts[target]
	if e.owner!=2 or e.burned or not tiles[target].seen:return "Gegner nicht sichtbar oder bereits erobert"
	for active in battles:
		if active.target==target:return "Bereits im Gefecht"
	if not b.get("occupied",false) or b.get("garrison",[]).is_empty():return "Keine Soldaten im Wachgebäude"
	var path:=army_path(b.p,target)
	if path.size()<2:return "Kein begehbarer Weg"
	var troops:Array=[]
	for i in range(mini(maxi(1,number),b.garrison.size())):troops.append(b.garrison.pop_back())
	b.occupied=not b.garrison.is_empty()
	battles.append({"id":next_battle_id,"source":source,"target":target,"path":path,"distance":0.0,"duel":0.0,"troops":troops,"state":"march"})
	next_battle_id+=1
	update_fog()
	return ""

func advance_battles(dt:float):
	for battle in battles.duplicate():
		if not enemy_posts.has(battle.target):
			return_soldiers(battle.get("troops",[]))
			battles.erase(battle)
			continue
		var e:Dictionary=enemy_posts[battle.target]
		if battle.state=="march":
			battle.distance=minf(float(battle.path.size()-1),float(battle.distance)+dt*float(military.march_speed))
			if battle.distance>=battle.path.size()-1:battle.state="duel";revision+=1
			continue
		var before:int=battle.troops.size()+e.garrison.size()
		Combat.rounds(military,battle,battle.troops,e.garrison,float(military.culture_power[culture])*ranged_bonus(),military.defender_power,dt)
		if before==battle.troops.size()+e.garrison.size() and not e.garrison.is_empty() and not battle.troops.is_empty():continue
		if e.garrison.is_empty() and not battle.troops.is_empty():
			e.owner=1;e.garrison=battle.troops.duplicate(true)
			secure_post(e,battle.path)
			battle_history.append({"id":battle.id,"target":battle.target,"result":"capture"})
			battles.erase(battle);update_fog()
		elif battle.troops.is_empty():
			if e.garrison.is_empty() and int(e.get("owner",2))==1:
				enemy_posts.erase(battle.target)
				revision+=1
			battle_history.append({"id":battle.id,"target":battle.target,"result":"repelled"})
			battles.erase(battle);update_fog()
		else:revision+=1

func touch_resource(p:Vector2i,visual:bool=true,geometry:bool=false):
	if visual:decor_epoch+=1
	if geometry:terrain_epoch+=1
	if rival_ref!=null:resource_changes[p]=true

func sync_resources_to(other):
	for p in resource_changes:
		for key in ["height","water"]:
			if other.tiles[p][key]!=tiles[p][key]:other.terrain_epoch+=1;break
		for key in ["trees","rock"]:
			if other.tiles[p][key]!=tiles[p][key]:other.decor_epoch+=1;break
		for key in ["height","water","trees","rock","ore","reserve"]:
			other.tiles[p][key]=tiles[p][key]
		if stone_reserves.has(p):other.stone_reserves[p]=stone_reserves[p]
		else:other.stone_reserves.erase(p)
	if not resource_changes.is_empty():other.revision+=1
	resource_changes.clear()

func adjust_priority(res:String,delta:int):
	var value:=clampi(int(transport_priorities.get(res,0))+delta,-5,5)
	if value==0:transport_priorities.erase(res)
	else:transport_priorities[res]=value

func job_path(a:Vector2i,target:Vector2i,max_steps:int)->Array:
	var queue:Array=[a]
	var previous:Dictionary={a:a}
	var depth:Dictionary={a:0}
	var cursor:=0
	while cursor<queue.size():
		var p:Vector2i=queue[cursor];cursor+=1
		if p==target:break
		if int(depth[p])>=max_steps:continue
		for d in Hex.DIRS:
			var q:Vector2i=p+d
			if previous.has(q) or not tiles.has(q) or tiles[q].water:continue
			if q!=target and (occupied.has(q) or (rival()!=null and rival().occupied.has(q))):continue
			previous[q]=p;depth[q]=int(depth[p])+1;queue.append(q)
	if not previous.has(target):return []
	var path:Array=[target]
	while path.front()!=a:path.push_front(previous[path.front()])
	return path

func job_candidate(b:Dictionary)->Dictionary:
	var radius:=int(job_rules[b.type].radius)
	var candidates:=Hex.range_cells(b.p,radius)
	candidates.sort_custom(func(a,c):return Hex.distance(a,b.p)<Hex.distance(c,b.p))
	for q in candidates:
		if not tiles.has(q) or occupied.has(q) or road_cells.has(q) or flags.has(q) or foreign_occupied(q) or job_claims.has(q) or tiles[q].water:continue
		if rival()!=null and (rival().job_claims.has(q) or territory(q)==2):continue
		if b.type=="wood" and int(tiles[q].trees)<=0:continue
		if b.type=="quarry" and int(stone_reserves.get(q,0))<2:continue
		if b.type=="forester":
			if tiles[q].trees>0 or tiles[q].ore!="" or bool(tiles[q].rock) or saplings.has(q) or (rival()!=null and rival().saplings.has(q)):continue
			# Preserve entrances around visible rocky ground; no knowledge of hidden
			# ore is required to avoid planting in front of mining terrain.
			var rocky_neighbor:=false
			for n in Hex.range_cells(q,1):
				if tiles.has(n) and tiles[n].rock:rocky_neighbor=true;break
			if rocky_neighbor:continue
		var path:=job_path(b.flag,q,radius*3+2)
		if path.size()<2:continue
		return {"target":q,"path":path}
	return {}

func advance_job(b:Dictionary,d:Dictionary,dt:float):
	var cfg:Dictionary=job_rules[b.type]
	if not b.has("job"):
		if b.get("paused",false) or not b.pending.is_empty() or route(b.flag,hq_flag).is_empty() or not assign_profession(b,d):return
		var pick:=job_candidate(b)
		if pick.is_empty():return
		job_claims[pick.target]=b.id
		revision+=1
		var travel:=float(pick.path.size()-1)/float(cfg.speed)
		b.job={"phase":"outbound","target":pick.target,"path":pick.path,"distance":0.0,"cargo":{},"progress":0.0,"work_seconds":maxf(float(cfg.minimum_work),float(d.cycle)*100./float(d.productivity)-2.*travel)}
		return
	var job:Dictionary=b.job
	if job.phase in ["outbound","return"]:
		job.distance=minf(float(job.path.size()-1),float(job.distance)+dt*float(cfg.speed))
		if job.distance<float(job.path.size()-1):return
		if job.phase=="outbound":
			job.phase="work";job.progress=0.0
		else:
			# No output enters stock, ledger or flag until the real worker returns.
			for res in job.cargo:
				b.pending[res]=int(job.cargo[res]);ledger(b,"output",res,int(job.cargo[res]))
			job_claims.erase(job.target);b.erase("job");revision+=1
		return
	job.progress+=dt
	if job.progress<float(job.work_seconds):return
	var q:Vector2i=job.target
	match b.type:
		"wood":
			if int(tiles[q].trees)>0:
				tiles[q].trees-=1
				if tiles[q].trees==0 and culture in construction.forestry.self_replant:
					saplings[q]=growth_clock+float(construction.forestry.growth_seconds)
				job.cargo.wood=int(d.output.wood)
				touch_resource(q)
				revision+=1
		"quarry":
			var amount:=mini(int(d.output.stone),int(stone_reserves.get(q,0)))
			if amount>0:
				stone_reserves[q]-=amount;job.cargo.stone=amount
				if int(stone_reserves[q])<=0:tiles[q].rock=false
				touch_resource(q);revision+=1
		"forester":
			if tiles[q].trees==0 and not occupied.has(q) and not road_cells.has(q) and not flags.has(q) and not foreign_occupied(q):
				saplings[q]=growth_clock+float(construction.forestry.growth_seconds);revision+=1
	job.phase="return";job.path.reverse();job.distance=0.0

# A new assignment starts at HQ. The walk is stored with the road so saving
# during deployment preserves both position and the outstanding assignment.
func dispatch_new(first_id:int):
	for r in roads:
		if r.get("ferry",false):continue
		if r.carrier_id<first_id and not r.has("approach"):continue
		if r.has("approach") and not r.approach.is_empty():continue
		var goal:Vector2i=r.a if r.dir>0 else r.b
		r.approach=walk_from_hq(goal)
		r.walked=0.
		r.wait_reason="Vom Haupthaus unterwegs" if not r.approach.is_empty() else "Anschluss ans Haupthaus fehlt"

func walk_from_hq(goal:Vector2i)->Array:
	var steps:Array=[start+Vector2i(0,1),hq_flag]
	var at:=hq_flag
	for edge in route(hq_flag,goal):
		var segment:Array=roads[edge].path.duplicate()
		if segment.front()!=at:segment.reverse()
		steps.append_array(segment.slice(1))
		at=segment.back()
	return steps if at==goal else []

func remove_link(index:int)->String:
	if index<0 or index>=roads.size():return "Weg auswählen"
	var r:Dictionary=roads[index]
	if not r.cargo.is_empty() or r.has("approach"):return "Träger ist unterwegs"
	for site in buildings.values():
		for field in ["crew_path","staff_path","march_path"]:
			if not site.has(field):continue
			var path:Array=site[field]
			for i in range(path.size()-1):
				if (path[i]==r.path[0] and path[i+1]==r.path[1]) or (path[i+1]==r.path[0] and path[i]==r.path[1]):
					return "Personal ist unterwegs"
	var reachable:Dictionary={r.a:true}
	var todo:Array=[r.a]
	while not todo.is_empty():
		var p:Vector2i=todo.pop_back()
		for i in graph.adjacency.get(p,[]):
			if i==index:continue
			var edge:Dictionary=roads[i]
			var other:Vector2i=edge.b if edge.a==p else edge.a
			if not reachable.has(other):
				reachable[other]=true
				todo.append(other)
	if not reachable.has(r.b):
		for endpoint in [r.a,r.b]:
			if graph.adjacency[endpoint].size()!=1:continue
			if not flags[endpoint].is_empty() or reserved.get(endpoint,0)>0:continue
			if buildings.values().any(func(b):return b.flag==endpoint):continue
			return unlink(index)
		return "Erst einen Umweg bauen"
	return unlink(index)

func unlink(index:int)->String:
	if roads[index].animal_id>0:animals_available+=1
	roads.remove_at(index)
	road_cells.clear()
	for i in range(roads.size()):
		if roads[i].get("ferry",false):continue
		var path:Array=roads[i].path
		for j in range(1,path.size()-1):road_cells[path[j]]=i
	graph.rebuild(roads)
	refresh_routes()
	rebuild_reservations()
	logistics_revision+=1
	decor_epoch+=1
	revision+=1
	return "Weg entfernt"

func salvage(site:Dictionary)->Dictionary:
	# Round once across the whole site. Allocate leftover units by largest remainder.
	var spent:Dictionary=site.get("build_spent",{})
	var fraction=clampf(float(construction.salvage_fraction),0.,1.)
	var result:Dictionary={}
	var remainders:Dictionary={}
	var total=0
	var allocated=0
	for item in spent:
		var n=int(spent[item])
		if n<=0:continue
		total+=n
		var share=n*fraction
		var whole=floori(share)
		if whole>0:result[item]=whole
		allocated+=whole
		remainders[item]=share-whole
	if total==0 or fraction==0.:return {}
	var keys=remainders.keys()
	keys.sort_custom(func(a,b):return a<b if remainders[a]==remainders[b] else remainders[a]>remainders[b])
	for i in range(maxi(1,floori(total*fraction))-allocated):
		var item=keys[i]
		result[item]=int(result.get(item,0))+1
	return result

func reclaim(items:Dictionary):
	for key in items:stock[key]=int(stock.get(key,0))+int(items[key])

func cancel_deliveries(id:int):
	for queue in flags.values()+roads.map(func(r):return r.cargo):
		for parcel in queue.duplicate():
			if parcel.target!=id:continue
			queue.erase(parcel)
			stock[parcel.res]=int(stock.get(parcel.res,0))+1
	rebuild_reservations()
	logistics_revision+=1

func restore_straight_link(flag:Vector2i,edges:Array)->bool:
	if edges.size()!=2 or not flags[flag].is_empty():return false
	var a:Dictionary=roads[edges[0]]
	var b:Dictionary=roads[edges[1]]
	# Keep a real transport junction if either carrier still has freight.
	for r in [a,b]:
		if not r.cargo.is_empty() or r.get("ferry",false):return false
	var path:Array=a.path.duplicate()
	var tail:Array=b.path.duplicate()
	if path.front()==flag:path.reverse()
	if tail.back()==flag:tail.reverse()
	if path.front()==tail.back():return false
	path.append_array(tail.slice(1))
	var merged:=new_road(path)
	merged.uses=maxi(a.uses,b.uses)
	merged.paved=a.paved and b.paved
	roads.append(merged)
	unlink(maxi(edges[0],edges[1]))
	unlink(mini(edges[0],edges[1]))
	flags.erase(flag)
	reserved.erase(flag)
	dispatch_new(merged.carrier_id)
	return true

func dismantle(id:int,ruined:bool=false,ignite:bool=false)->String:
	if id<=1 or not buildings.has(id):return "Hauptquartier geschützt"
	var b:Dictionary=buildings[id]
	if b.get("captured",false) or (b.has("fire") and not ruined):return "Fremder Posten"
	cancel_deliveries(id)
	if crew.has(id):
		var tool:String=b.get("crew_tool","tools")
		stock[tool]=int(stock.get(tool,0))+int(construction.tool_count)
	if b.has("bound_tool"):
		stock[b.bound_tool]=int(stock.get(b.bound_tool,0))+1
	if not ruined:
		reclaim(salvage(b))
		reclaim(b.stock)
		reclaim(b.pending)
		reclaim(b.get("job",{}).get("cargo",{}))
		return_soldiers(b.get("garrison",[]))
		return_soldiers(b.get("stationed",[]))
	if b.has("march_unit"):return_soldiers([b.march_unit])
	elif b.has("march_path"):stock.soldier+=1
	var realm=Realms.state(self)
	if not realm.voyage.is_empty() and (realm.voyage.origin==b.flag or realm.voyage.target==id):
		var v:Dictionary=realm.voyage
		var v_res:String=String(v.get("resource",""))
		if v_res!="" and int(v.get("cargo",0))>0:stock[v_res]=int(stock.get(v_res,0))+int(v.cargo)
		realm.ships+=1
		realm.voyage={}
	for cell in job_claims.keys():
		if job_claims[cell]==id:job_claims.erase(cell)
	crew.erase(id)
	professions.erase(id)
	if ignite:
		var shell:Dictionary={}
		for key in ["id","type","p","rot","size","flag","done","phase","existing_flag","split_entrance"]:
			if b.has(key):shell[key]=b[key]
		shell.merge({"paused":true,"fire":float(military.fire_seconds),"occupied":false,"stock":{},"pending":{},"requested":{},"progress":0.,"garrison":[],"builder":0})
		buildings[id]=shell
		revision+=1
		return "Gebäude brennt"
	for cell in building_cells(b):occupied.erase(cell)
	buildings.erase(id)
	# Preserve junctions and pre-existing network flags. Remove only private spurs.
	var edges:Array=graph.adjacency.get(b.flag,[])
	if b.get("split_entrance",false) and edges.size()==2:
		restore_straight_link(b.flag,edges.duplicate())
	elif not b.get("existing_flag",false) and edges.size()<=1:
		if edges.size()==1:
			var edge:Dictionary=roads[edges[0]]
			if edge.get("ferry",false):realm.settlements.erase(edge.b)
			var other:Vector2i=edge.b if edge.a==b.flag else edge.a
			for parcel in edge.cargo+(flags[b.flag] if flags.has(b.flag) else []):
				if parcel.dest==other:
					parcel.reserved=null
					if not transfer(other,edges[0],parcel):
						stock[parcel.res]=int(stock.get(parcel.res,0))+1
						if buildings.has(parcel.target) and parcel.target!=1:
							var receiver:Dictionary=buildings[parcel.target]
							receiver.requested[parcel.res]=maxi(0,int(receiver.requested.get(parcel.res,0))-1)
				else:
					parcel.reserved=null
					parcel.erase("exchange")
					flags[other].append(parcel)
			unlink(edges[0])
		elif flags.has(b.flag):
			for parcel in flags[b.flag]:
				stock[parcel.res]=int(stock.get(parcel.res,0))+1
				if buildings.has(parcel.target) and parcel.target!=1:
					var receiver_unlinked:Dictionary=buildings[parcel.target]
					receiver_unlinked.requested[parcel.res]=maxi(0,int(receiver_unlinked.requested.get(parcel.res,0))-1)
		flags.erase(b.flag)
		reserved.erase(b.flag)
		refresh_routes()
		rebuild_reservations()
	decor_epoch+=1
	update_fog()
	return "Gebäude entfernt"

func available_reserve()->int:
	var count=int(stock.get("soldier",0))
	for site in buildings.values():
		count+=site.get("stationed",[]).size()+int(site.get("march_home",false))
	for post in enemy_posts.values():
		if post.owner==1 and post.get("march_home",false):count+=1
	return count

func at_goal(b:Dictionary,d:Dictionary)->bool:
	var goal:=int(b.get("goal",0))
	if goal<=0 or d.output.is_empty():return false
	for res in d.output:
		if (available_reserve() if res=="soldier" else int(stock.get(res,0)))<goal:return false
	return true

func fortify(b:Dictionary)->String:
	if not military.garrisons.has(b.type) or not b.occupied or b.get("captured",false):return "Besetztes Wachgebäude wählen"
	if b.get("fortified",false):return "Palisade steht bereits"
	b.fortifying=true
	return "Palisade angefordert · %d × %s"%[industry.palisade,"Holz" if industry.timber[culture]=="wood" else "Bretter"]

# --- Third-person player avatar interaction hooks ---
func player_pickup_from_flag(flag_pos: Vector2i) -> Dictionary:
	if not flags.has(flag_pos) or flags[flag_pos].is_empty():
		return {"ok": false, "message": "Keine Ware an dieser Fahne"}
	var parcel: Dictionary = flags[flag_pos].pop_front()
	if parcel.get("reserved", null) != null:
		var q: Vector2i = parcel.reserved
		reserved[q] = maxi(0, int(reserved.get(q, 0)) - 1)
		parcel.reserved = null
	parcel.erase("exchange")
	logistics_revision += 1
	return {"ok": true, "parcel": parcel}

func sanitize_player_parcel(parcel: Dictionary) -> void:
	if parcel.is_empty():
		return
	var target_id := int(parcel.get("target", 1))
	if target_id != 1:
		var invalid_target := not buildings.has(target_id)
		if not invalid_target:
			var tb: Dictionary = buildings[target_id]
			if tb.has("fire") or bool(tb.get("captured", false)):
				invalid_target = true
		if invalid_target:
			parcel["target"] = 1
			parcel["dest"] = hq_flag
			parcel["path"] = []
			parcel["route_rev"] = -1
			parcel["reserved"] = null
			parcel.erase("exchange")

func player_drop_at_flag(flag_pos: Vector2i, parcel: Dictionary) -> Dictionary:
	if parcel.is_empty() or not flags.has(flag_pos):
		return {"ok": false, "message": "Keine gültige Fahne"}
	sanitize_player_parcel(parcel)
	var is_final: bool = destination(parcel) == flag_pos
	if not transfer(flag_pos, -1, parcel):
		return {"ok": false, "message": "Lager oder Fahne ist voll"}
	return {"ok": true, "delivered": is_final}

func player_return_parcel(parcel: Dictionary, preferred_flag: Vector2i, near_cell: Vector2i) -> Dictionary:
	if parcel.is_empty():
		return {"ok": true, "returned": "none"}
	sanitize_player_parcel(parcel)
	if flags.has(preferred_flag) and transfer(preferred_flag, -1, parcel):
		return {"ok": true, "returned": "preferred_flag"}
	for q in Hex.range_cells(near_cell, 3):
		if flags.has(q) and transfer(q, -1, parcel):
			return {"ok": true, "returned": "nearby_flag"}
	var res := String(parcel.get("res", ""))
	if res != "":
		stock[res] = int(stock.get(res, 0)) + 1
		var target_id := int(parcel.get("target", 1))
		if target_id > 1 and buildings.has(target_id):
			var b: Dictionary = buildings[target_id]
			b.requested[res] = maxi(0, int(b.requested.get(res, 0)) - 1)
		logistics_revision += 1
	return {"ok": true, "returned": "hq_stock"}

func player_help_construction(building_id: int, boost_seconds: float = 0.75) -> Dictionary:
	if not buildings.has(building_id) or boost_seconds <= 0.0:
		return {"ok": false, "message": "Keine Baustelle"}
	var b: Dictionary = buildings[building_id]
	if b.has("fire"):
		return {"ok": false, "message": "Gebäude brennt"}
	if bool(b.get("done", false)):
		return {"ok": false, "message": "Bereits fertig"}
	if not crew.has(b.id) or b.has("crew_path") or not bool(b.get("phase_paid", false)):
		return {"ok": false, "message": "Baustelle wartet auf Bauarbeiter oder Material"}
	var prev_phase := int(b.get("phase", 0))
	advance_construction(b, boost_seconds)
	return {"ok": true, "completed": bool(b.get("done", false)), "phase_advanced": int(b.get("phase", 0)) > prev_phase}

func player_chop_tree(cell: Vector2i) -> Dictionary:
	if not tiles.has(cell):
		return {"ok": false, "message": "Ungültiges Feld"}
	var tile: Dictionary = tiles[cell]
	if bool(tile.get("water", false)) or int(tile.get("trees", 0)) <= 0:
		return {"ok": false, "message": "Kein Baum auf diesem Feld"}
	if territory(cell) == 2:
		return {"ok": false, "message": "Fremdes Gebiet"}
	tile.trees = int(tile.trees) - 1
	if int(tile.trees) == 0 and culture in construction.forestry.self_replant:
		saplings[cell] = growth_clock + float(construction.forestry.growth_seconds)
	touch_resource(cell)
	revision += 1
	if flags.has(hq_flag):
		var parcel := {
			"id": next_parcel_id,
			"res": "wood",
			"n": 1,
			"target": 1,
			"dest": hq_flag,
			"path": [],
			"route_rev": -1,
			"reserved": null
		}
		next_parcel_id += 1
		return {"ok": true, "parcel": parcel}
	stock.wood = int(stock.get("wood", 0)) + 1
	return {"ok": true, "parcel": {}}

func ranged_bonus()->float:
	for b in buildings.values():
		if b.done and not b.has("fire") and not b.get("paused",false) and b.type in ["crossbow","bowmaker"]:
			return 1.08
	return 1.0
