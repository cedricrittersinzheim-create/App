extends RefCounted
## Endless mode rules: resource regeneration, periodic world events, and AI difficulty scaling.
const Hex=preload("res://hex_grid.gd")
const Realms=preload("res://realms.gd")

const REGEN_INTERVAL:=600       # 60 in-game seconds (10 ticks/s)
const EVENT_INTERVAL:=3600      # 6 in-game minutes
const TIER_INTERVAL:=18000      # difficulty scales every 30 in-game minutes
const MAX_TIER:=5
const MAX_LOG:=20
const MIN_TREES_RATIO:=0.05
const LOW_ORE_THRESHOLD:=18

static func enable(s,rival=null)->Dictionary:
	var r:Dictionary=Realms.state(s)
	r.endless=true
	r.endless_mode=true
	r.endless_tier=0
	r.next_regen_tick=int(s.simulation_ticks)+REGEN_INTERVAL
	r.next_event_tick=int(s.simulation_ticks)+EVENT_INTERVAL
	r.endless_events=[]
	r.regen_count=0
	r.result=""
	if rival!=null and rival.active:
		if rival.base_settings.is_empty():
			rival.base_settings=rival.settings.duplicate(true)
		rival.endless_tier=-1
		scale_difficulty(rival)
	return r

static func is_enabled(s)->bool:
	if s==null or not s.buildings.has(1):return false
	return bool(Realms.state(s).get("endless_mode",false))

static func _rng(s,salt:int)->RandomNumberGenerator:
	var rng:=RandomNumberGenerator.new()
	rng.seed=int(s.seed_value)*1000003+int(s.simulation_ticks)*31+salt
	return rng

static func _tile_free(s,p:Vector2i)->bool:
	if not s.tiles.has(p):return false
	var t:Dictionary=s.tiles[p]
	if t.water:return false
	if s.occupied.has(p) or s.flags.has(p) or s.road_cells.has(p) or s.saplings.has(p):return false
	if s.foreign_occupied(p):return false
	var other=s.rival()
	if other!=null and (other.flags.has(p) or other.road_cells.has(p) or other.saplings.has(p)):return false
	if Hex.distance(p,s.start)<4:return false
	if other!=null and Hex.distance(p,other.start)<4:return false
	return true

static func _add_stock(s,res:String,amount:int)->int:
	if amount<=0 or not s.has_storage(1,res):return 0
	var cur:=int(s.stock.get(res,0))
	var limit:=int(s.storage_limit(1))
	var added:=mini(amount,maxi(0,limit-cur))
	if added>0:s.stock[res]=cur+added
	return added

static func tick(s):
	if not is_enabled(s):return
	var r:Dictionary=Realms.state(s)
	r.endless=true
	r.result=""
	if s.simulation_ticks>=int(r.get("next_regen_tick",REGEN_INTERVAL)):
		r.next_regen_tick=int(s.simulation_ticks)+REGEN_INTERVAL
		regenerate_resources(s,r)
	if s.simulation_ticks>=int(r.get("next_event_tick",EVENT_INTERVAL)):
		r.next_event_tick=int(s.simulation_ticks)+EVENT_INTERVAL
		trigger_event(s,r)

static func regenerate_resources(s,r:Dictionary={})->Dictionary:
	var rng:=_rng(s,17)
	var summary:={"trees":0,"ores":0,"stone":0}
	var total_trees:=0
	var adjacent_forest:Array=[]
	var open_land:Array=[]
	var low_ores:Array=[]
	var ore_counts:Dictionary={}
	for ot in s.ore_types:ore_counts[ot]=0
	var total_stone:=0
	var quarry_rocks:=0
	var stone_candidates:Array=[]
	var ore_candidates:Array=[]

	var tiles:Dictionary=s.tiles
	var occupied:Dictionary=s.occupied
	var flags:Dictionary=s.flags
	var road_cells:Dictionary=s.road_cells
	var saplings:Dictionary=s.saplings
	var stone_reserves:Dictionary=s.stone_reserves
	var start_p:Vector2i=s.start
	var other=s.rival()
	var has_other:bool=other!=null
	var other_start:Vector2i=other.start if has_other else Vector2i(-9999,-9999)
	var other_occ:Dictionary=other.occupied if has_other else {}
	var other_flags:Dictionary=other.flags if has_other else {}
	var other_roads:Dictionary=other.road_cells if has_other else {}
	var other_saplings:Dictionary=other.saplings if has_other else {}

	for p in tiles:
		var t:Dictionary=tiles[p]
		if t.water:continue
		var tr:int=int(t.trees)
		total_trees+=tr
		var ore_name:String=t.ore
		if ore_name!="":
			var res_amt:int=int(t.reserve)
			if res_amt>0:ore_counts[ore_name]=int(ore_counts.get(ore_name,0))+1
			if res_amt<=LOW_ORE_THRESHOLD:low_ores.append(p)
			continue
		var is_rock:bool=t.rock
		if is_rock:
			var sr:=int(stone_reserves.get(p,0))
			total_stone+=sr
			if sr>=2:quarry_rocks+=1
		if occupied.has(p) or flags.has(p) or road_cells.has(p) or saplings.has(p):continue
		if has_other and (other_occ.has(p) or other_flags.has(p) or other_roads.has(p) or other_saplings.has(p)):continue
		var dx:int=int(p.x)-start_p.x;var dy:int=int(p.y)-start_p.y
		if (absi(dx)+absi(dx+dy)+absi(dy))/2<4:continue
		if has_other:
			var odx:int=int(p.x)-other_start.x;var ody:int=int(p.y)-other_start.y
			if (absi(odx)+absi(odx+ody)+absi(ody))/2<4:continue
		if not is_rock and tr<3:
			if tr>0:
				adjacent_forest.append(p)
			else:
				open_land.append(p)
		if tr==0:
			if not is_rock:stone_candidates.append(p)
			if float(t.height)>=0.35 or is_rock:ore_candidates.append(p)

	# 1. Natural forest regrowth (prefer tiles adjacent to existing trees without scanning every open tile)
	var min_trees:=maxi(40,int(float(tiles.size())*MIN_TREES_RATIO))
	var tree_budget:=12 if total_trees<min_trees else 6
	if adjacent_forest.size()<tree_budget and not open_land.is_empty():
		var probes:=mini(open_land.size(),96)
		for _k in range(probes):
			var p:Vector2i=open_land[rng.randi_range(0,open_land.size()-1)]
			for d in Hex.DIRS:
				var q:Vector2i=p+d
				if tiles.has(q) and int(tiles[q].trees)>0:
					if not adjacent_forest.has(p):adjacent_forest.append(p)
					break
			if adjacent_forest.size()>=tree_budget*2:break
	var tree_pool:Array=adjacent_forest if not adjacent_forest.is_empty() else open_land
	for _i in range(mini(tree_budget,tree_pool.size())):
		var idx:=rng.randi_range(0,tree_pool.size()-1)
		var p:Vector2i=tree_pool[idx]
		tree_pool[idx]=tree_pool[tree_pool.size()-1]
		tree_pool.pop_back()
		tiles[p].trees=mini(4,int(tiles[p].trees)+1)
		s.touch_resource(p)
		summary.trees+=1

	# 2. Ore deposit replenishment & new vein emergence
	var full_ore:=int(s.industry.ore_deposit)
	var ore_boost:=maxi(15,full_ore/2)
	for _i in range(mini(3,low_ores.size())):
		var idx:=rng.randi_range(0,low_ores.size()-1)
		var p:Vector2i=low_ores[idx]
		low_ores[idx]=low_ores[low_ores.size()-1]
		low_ores.pop_back()
		tiles[p].reserve=mini(full_ore,int(tiles[p].reserve)+ore_boost)
		s.touch_resource(p)
		summary.ores+=1

	for ot in s.ore_types:
		if int(ore_counts.get(ot,0))>0:continue
		var pool:Array=ore_candidates if not ore_candidates.is_empty() else stone_candidates
		if pool.is_empty():break
		var idx:=rng.randi_range(0,pool.size()-1)
		var p:Vector2i=pool[idx]
		pool[idx]=pool[pool.size()-1]
		pool.pop_back()
		tiles[p].ore=ot
		tiles[p].rock=true
		tiles[p].trees=0
		tiles[p].reserve=full_ore
		stone_reserves.erase(p)
		s.touch_resource(p)
		summary.ores+=1

	# 3. Stone reserve replenishment
	var min_stone:=maxi(80,int(s.size)*2)
	if (total_stone<min_stone or quarry_rocks<8) and not stone_candidates.is_empty():
		var cap:=int(s.construction.quarry.capacity)
		var added_s:=0
		while added_s<4 and not stone_candidates.is_empty():
			var idx:=rng.randi_range(0,stone_candidates.size()-1)
			var p:Vector2i=stone_candidates[idx]
			stone_candidates[idx]=stone_candidates[stone_candidates.size()-1]
			stone_candidates.pop_back()
			if tiles[p].ore!="":continue
			tiles[p].rock=true
			stone_reserves[p]=cap
			s.touch_resource(p)
			summary.stone+=1
			added_s+=1

	if summary.trees>0 or summary.ores>0 or summary.stone>0:
		s.decor_epoch+=1
		s.revision+=1
	if not r.is_empty():
		r.regen_count=int(r.get("regen_count",0))+1
	return summary

static func trigger_event(s,r:Dictionary={})->Dictionary:
	if r.is_empty():r=Realms.state(s)
	var rng:=_rng(s,73)
	var pool:Array=["harvest","vein","forest","caravan","quarry_find"]
	if s.rival()!=null:pool.append("raid")
	var ev_id:String=pool[rng.randi_range(0,pool.size()-1)]
	var msg:=""
	match ev_id:
		"harvest":
			var g:=_add_stock(s,"grain",4)
			var f:=_add_stock(s,"fish",4)
			r.blessing=maxi(int(r.get("blessing",0)),int(s.simulation_ticks)+600)
			msg="Endlosspiel · Reiche Ernte: +%d Korn, +%d Fisch und 60 s Segen."%[g,f]
		"vein":
			var replenished:=0
			var full_ore:=int(s.industry.ore_deposit)
			var ore_tiles:Array=[]
			for p in s.tiles:
				if s.tiles[p].ore!="" and int(s.tiles[p].reserve)<full_ore:ore_tiles.append(p)
			for _i in range(mini(4,ore_tiles.size())):
				var idx:=rng.randi_range(0,ore_tiles.size()-1)
				var p:Vector2i=ore_tiles[idx]
				ore_tiles.remove_at(idx)
				s.tiles[p].reserve=full_ore
				s.touch_resource(p)
				replenished+=1
			var ir:=_add_stock(s,"iron",2)
			var co:=_add_stock(s,"coal",2)
			msg="Endlosspiel · Neue Erzader: %d Lagerstätten aufgefüllt (+%d Eisen, +%d Kohle)."%[replenished,ir,co]
		"forest":
			for p in s.saplings.keys():
				s.saplings[p]=maxf(s.growth_clock,float(s.saplings[p])-30.)
			var reg:=regenerate_resources(s,{})
			msg="Endlosspiel · Waldblüte: %d neue Bäume sprießen in den Wäldern."%int(reg.trees)
		"caravan":
			var timber:String=String(s.industry.timber.get(s.culture,"boards"))
			var t_add:=_add_stock(s,timber,4)
			var st_add:=_add_stock(s,"stone",4)
			var tl_add:=_add_stock(s,"tools",1)
			var t_name:="Holz" if timber=="wood" else "Bretter"
			msg="Endlosspiel · Händlerkarawane: +%d %s, +%d Stein, +%d Werkzeug."%[t_add,t_name,st_add,tl_add]
		"quarry_find":
			var cap:=int(s.construction.quarry.capacity)
			var cands:Array=[]
			for p in s.tiles:
				var t:Dictionary=s.tiles[p]
				if not t.rock and t.ore=="" and int(t.trees)==0 and _tile_free(s,p):cands.append(p)
			var added_rocks:=0
			for _i in range(mini(3,cands.size())):
				var idx:=rng.randi_range(0,cands.size()-1)
				var p:Vector2i=cands[idx]
				cands.remove_at(idx)
				s.tiles[p].rock=true
				s.stone_reserves[p]=cap
				s.touch_resource(p)
				added_rocks+=1
			if added_rocks>0:
				s.decor_epoch+=1
				s.revision+=1
			var st:=_add_stock(s,"stone",3)
			msg="Endlosspiel · Steinbruch-Fund: %d neue Felsen entdeckt (+%d Stein)."%[added_rocks,st]
		"raid":
			var other=s.rival()
			if other!=null:
				var other_timber:String=String(s.industry.timber.get(other.culture,"boards"))
				_add_stock(other,other_timber,3)
				_add_stock(other,"stone",3)
			msg="Endlosspiel · Grenzspannung: Späher melden Bewegungen beim Gegner."
	var entry:={"tick":int(s.simulation_ticks),"id":ev_id,"text":msg}
	var log:Array=r.get("endless_events",[])
	log.append(entry)
	if log.size()>MAX_LOG:log=log.slice(log.size()-MAX_LOG)
	r.endless_events=log
	r.message=msg
	return entry

static func scale_difficulty(controller)->int:
	if controller==null or not controller.active or controller.human==null:return 0
	if not is_enabled(controller.human):return 0
	if controller.base_settings.is_empty():
		controller.base_settings=controller.settings.duplicate(true)
	var tier:=clampi(int(controller.human.simulation_ticks)/TIER_INTERVAL,0,MAX_TIER)
	if tier==int(controller.endless_tier):return tier
	controller.endless_tier=tier
	var base:Dictionary=controller.base_settings
	controller.settings={
		"interval":maxf(3.0,float(base.interval)-float(tier)*1.2),
		"max_sites":mini(4,int(base.max_sites)+int(tier/2)),
		"max_buildings":int(base.max_buildings)+tier*4,
		"attack_check":maxf(10.0,float(base.attack_check)-float(tier)*4.0),
		"aggression":bool(base.aggression) or tier>=1
	}
	var r:Dictionary=Realms.state(controller.human)
	r.endless_tier=tier
	if tier>0:
		r.message="Endlosspiel · Stufe %d: Der Gegner baut seine Streitmacht aus."%tier
	return tier
