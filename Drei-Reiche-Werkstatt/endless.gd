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

	for p in s.tiles:
		var t:Dictionary=s.tiles[p]
		if t.water:continue
		total_trees+=int(t.trees)
		if t.ore!="":
			if int(t.reserve)>0:ore_counts[t.ore]=int(ore_counts.get(t.ore,0))+1
			if int(t.reserve)<=LOW_ORE_THRESHOLD:low_ores.append(p)
		elif t.rock:
			var sr:=int(s.stone_reserves.get(p,0))
			total_stone+=sr
			if sr>=2:quarry_rocks+=1
		if _tile_free(s,p):
			if not t.rock and t.ore=="" and int(t.trees)<3:
				var near_tree:=false
				if int(t.trees)>0:near_tree=true
				else:
					for d in Hex.DIRS:
						var q:Vector2i=p+d
						if s.tiles.has(q) and int(s.tiles[q].trees)>0:
							near_tree=true
							break
				if near_tree:adjacent_forest.append(p)
				else:open_land.append(p)
			if t.ore=="" and int(t.trees)==0:
				if not t.rock:stone_candidates.append(p)
				if float(t.height)>=0.35 or t.rock:ore_candidates.append(p)

	# 1. Natural forest regrowth
	var min_trees:=maxi(40,int(float(s.tiles.size())*MIN_TREES_RATIO))
	var tree_budget:=12 if total_trees<min_trees else 6
	var tree_pool:Array=adjacent_forest if not adjacent_forest.is_empty() else open_land
	for _i in range(mini(tree_budget,tree_pool.size())):
		var idx:=rng.randi_range(0,tree_pool.size()-1)
		var p:Vector2i=tree_pool[idx]
		tree_pool.remove_at(idx)
		s.tiles[p].trees=mini(4,int(s.tiles[p].trees)+1)
		s.touch_resource(p)
		summary.trees+=1

	# 2. Ore deposit replenishment & new vein emergence
	var full_ore:=int(s.industry.ore_deposit)
	var ore_boost:=maxi(15,full_ore/2)
	for _i in range(mini(3,low_ores.size())):
		var idx:=rng.randi_range(0,low_ores.size()-1)
		var p:Vector2i=low_ores[idx]
		low_ores.remove_at(idx)
		s.tiles[p].reserve=mini(full_ore,int(s.tiles[p].reserve)+ore_boost)
		s.touch_resource(p)
		summary.ores+=1

	for ot in s.ore_types:
		if int(ore_counts.get(ot,0))>0:continue
		var pool:Array=ore_candidates if not ore_candidates.is_empty() else stone_candidates
		if pool.is_empty():break
		var idx:=rng.randi_range(0,pool.size()-1)
		var p:Vector2i=pool[idx]
		pool.remove_at(idx)
		s.tiles[p].ore=ot
		s.tiles[p].rock=true
		s.tiles[p].trees=0
		s.tiles[p].reserve=full_ore
		s.stone_reserves.erase(p)
		s.touch_resource(p)
		summary.ores+=1

	# 3. Stone reserve replenishment
	var min_stone:=maxi(80,int(s.size)*2)
	if (total_stone<min_stone or quarry_rocks<8) and not stone_candidates.is_empty():
		var cap:=int(s.construction.quarry.capacity)
		for _i in range(mini(4,stone_candidates.size())):
			var idx:=rng.randi_range(0,stone_candidates.size()-1)
			var p:Vector2i=stone_candidates[idx]
			stone_candidates.remove_at(idx)
			s.tiles[p].rock=true
			s.stone_reserves[p]=cap
			s.touch_resource(p)
			summary.stone+=1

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
				_add_stock(other,"boards",3)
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
