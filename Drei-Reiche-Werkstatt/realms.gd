extends RefCounted
const Hex=preload("res://hex_grid.gd")
const SITES=["house","storage","port","shipyard","shrine"]
static func state(s)->Dictionary:
	var h:Dictionary=s.buildings[1]
	if not h.has("realm"):
		h.realm={"people":0,"ships":0,"voyage":{},"blessing":0,"blessing_power":1.2,"blessing_specialty":1.5,"peace":0,"peace_count":0,"peace_cooldown":0,"allies":false,"result":"","message":"","training":true,"settlements":[],"trade":0,"monument_stage":0}
	return h.realm
static func depot_wares(s)->Array:
	var timber:String=s.industry.timber[s.culture]
	var wares:Array=[timber,"stone","iron","coal","grain"]
	if s.culture=="river":
		for extra in ["clay","brick"]:
			if extra not in wares:wares.append(extra)
	return wares
static func harbor(s,cells:Array)->Vector2i:
	for p in cells:
		for d in Hex.DIRS:
			var q:Vector2i=p+d
			if s.tiles.has(q) and s.tiles[q].water:return q
	return Vector2i(-1,-1)
static func active(s,b)->bool:
	return b.done and not b.has("fire") and not b.get("paused",false) and not s.route(b.flag,s.hq_flag).is_empty()
static func sites(s,kind:String)->Array:
	var list:Array=[]
	for b in s.buildings.values():
		if b.type==kind and active(s,b):list.append(b)
	return list
static func total_soldiers(s)->int:
	var n:=int(s.stock.get("soldier",0))
	for b in s.buildings.values():
		n+=b.get("garrison",[]).size()+b.get("stationed",[]).size()
	return n
static func tick(s):
	var r=state(s)
	var homes:int=sites(s,"house").size()
	r.people=mini(homes*int(s.industry.residents_per_home),int(r.people)+(1 if s.simulation_ticks%int(s.industry.growth_ticks)==0 else 0))
	var target_qty:=int(s.industry.depot_target)
	var wares:=depot_wares(s)
	for depot in sites(s,"storage"):
		for res in wares:
			if s.stock.get(res,0)>target_qty:s.order(depot,res,target_qty)
	var timber:String=s.industry.timber[s.culture]
	for yard in sites(s,"shipyard"):
		if not yard.get("commission",false):continue
		s.order(yard,timber,int(s.industry.ship_timber))
		s.order(yard,"iron",int(s.industry.ship_iron))
		if yard.stock.get(timber,0)<s.industry.ship_timber or yard.stock.get("iron",0)<s.industry.ship_iron:continue
		yard.progress+=1
		if yard.progress>=s.industry.ship_seconds:
			yard.stock[timber]-=int(s.industry.ship_timber)
			yard.stock.iron-=int(s.industry.ship_iron)
			yard.progress=0
			yard.commission=false
			r.ships+=1
			r.message="Ein Segler ist bereit."
	if not r.voyage.is_empty():sail(s,r)
	preload("res://endless.gd").tick(s)
static func supply(s,b,res:String,n:int)->int:
	if b.type=="storage" or res not in depot_wares(s):return 0
	var sent:=0
	var nearby=sites(s,"storage")
	nearby.sort_custom(func(a,c):return Hex.distance(a.p,b.p)<Hex.distance(c.p,b.p))
	for depot in nearby:
		var qty:int=mini(n-sent,depot.stock.get(res,0))
		if qty<=0:continue
		var amount:int=s.shipment(depot.flag,b.flag,res,qty,b.id)
		depot.stock[res]-=amount
		sent+=amount
		if sent>=n:break
	return sent
static func launch(s,expedition:bool)->String:
	var r=state(s)
	if r.ships<1 or not r.voyage.is_empty():return "Ein freier Segler wird benötigt."
	var ports=sites(s,"port")
	if ports.is_empty():return "Verbinde einen Hafen mit dem Haupthaus."
	var origin=ports[0]
	var start=harbor(s,s.building_cells(origin))
	var targets:Dictionary={}
	for b in ports.slice(1):targets[harbor(s,s.building_cells(b))]=b.id
	var queue:Array=[start]
	var parent:Dictionary={start:start}
	var end=start
	var land:=Vector2i(-1,-1)
	var i:=0
	while i<queue.size():
		var p:Vector2i=queue[i]
		i+=1
		if not expedition and targets.has(p):
			end=p
			break
		for d in Hex.DIRS:
			var q:Vector2i=p+d
			if parent.has(q) or not s.tiles.has(q):continue
			if s.tiles[q].water:
				queue.append(q)
				parent[q]=p
			elif expedition and s.territory(q)==0 and not s.foreign_occupied(q) and not s.enemy_posts.has(q) and not s.occupied.has(q) and not s.tiles[q].rock and s.tiles[q].ore=="" and s.tiles[q].trees==0 and not s.flags.has(q) and not s.road_cells.has(q) and s.slope(q)<=float(s.build_rules.flag.max_slope) and Hex.distance(q,start)>Hex.distance(land if land.x>=0 else start,start):
				end=p
				land=q
	if end==start:return "Kein erreichbares Ziel an diesem Gewässer."
	var timber:String=s.industry.timber[s.culture]
	var cost:=int(s.industry.expedition if expedition else s.industry.freight)
	if s.stock.get(timber,0)<cost:return "Es fehlt Holz." if timber=="wood" else "Es fehlen Bretter."
	var path:Array=[end]
	while path.front()!=start:path.push_front(parent[path.front()])
	s.stock[timber]-=cost
	r.voyage={"origin":origin.flag,"path":path,"index":0,"land":land,"resource":timber,"cargo":cost,"target":0 if expedition else targets[end],"start":s.simulation_ticks}
	r.ships-=1
	return "Segler ausgelaufen"
static func sail(s,r):
	var v:Dictionary=r.voyage
	var timber:String=v.get("resource","boards")
	v.index=mini(v.index+1,v.path.size()-1)
	for p in Hex.range_cells(v.path[v.index],3):
		if s.tiles.has(p) and not s.tiles[p].seen:
			s.tiles[p].seen=true
			s.terrain_epoch+=1
			s.revision+=1
	if v.index<v.path.size()-1:return
	if v.target>0 and s.buildings.has(v.target):
		var b=s.buildings[v.target]
		b.pending[timber]=b.pending.get(timber,0)+v.cargo
		r.message="Fracht gelöscht. Träger übernehmen den Rücktransport."
	elif v.target==0 and s.flags.has(v.origin) and s.tiles.has(v.land) and s.territory(v.land)==0 and not s.foreign_occupied(v.land) and not s.flags.has(v.land) and not s.occupied.has(v.land) and s.tiles[v.land].trees==0 and not s.job_claims.has(v.land):
		r.settlements.append(v.land)
		s.update_fog()
		s.revision+=1
		if s.add_flag(v.land,true):
			var path:Array=v.path.duplicate()
			path.push_front(v.origin)
			path.append(v.land)
			var link:Dictionary=s.new_road(path)
			link.ferry=true
			s.roads.append(link)
			s.graph.add_edge(s.roads.size()-1,link)
			s.logistics_revision+=1
			r.message="Außenposten gegründet. Die Fähre versorgt die neue Fahne."
			r.voyage={}
			return
		r.settlements.erase(v.land)
		s.update_fog()
		var origin_ports=sites(s,"port")
		if not origin_ports.is_empty():
			origin_ports[0].pending[timber]=origin_ports[0].pending.get(timber,0)+v.cargo
		else:
			s.stock[timber]=mini(s.storage_limit(1),int(s.stock.get(timber,0))+v.cargo)
		r.message="Anlandung gescheitert. Ladung zurückgegeben."
	else:
		var origin=sites(s,"port")
		if not origin.is_empty():
			var b=origin[0]
			b.pending[timber]=b.pending.get(timber,0)+v.cargo
		else:
			s.stock[timber]=mini(s.storage_limit(1),int(s.stock.get(timber,0))+v.cargo)
		r.message="Ziel blockiert. Fracht zurückgegeben."
	r.ships+=1
	r.voyage={}
static func build_monument_stage(s,r:Dictionary)->String:
	var stages:Array=s.industry.get("monument_stages",[])
	var cur:=int(r.get("monument_stage",0))
	if cur>=stages.size():return "Weltwunder bereits vollendet!"
	var stage:Dictionary=stages[cur]
	var timber:String=s.industry.timber[s.culture]
	for k in stage:
		if k=="name":continue
		var res:String=timber if k=="timber" else k
		if int(s.stock.get(res,0))<int(stage[k]):
			return "Fehlt für %s: %d × %s"%[stage.name,int(stage[k]),res]
	for k in stage:
		if k=="name":continue
		var res:String=timber if k=="timber" else k
		s.stock[res]-=int(stage[k])
	r.monument_stage=cur+1
	r.message="Weltwunder-Stufe %d/%d errichtet: %s"%[cur+1,stages.size(),stage.name]
	return r.message
static func command(s,op:String)->String:
	var r=state(s)
	if s.industry.offerings.has(op):
		var offer:Dictionary=s.industry.offerings[op]
		if offer.get("culture",s.culture)!=s.culture:return "Abgabe nicht verfügbar"
		if r.blessing>s.simulation_ticks:return "Segen bereits aktiv"
		var amount:=int(offer.amount)
		if sites(s,"shrine").is_empty() or s.stock.get(offer.resource,0)<amount:
			return "Kulturstätte und %d × %s benötigt."%[amount,offer.label]
		s.stock[offer.resource]-=amount
		var dur:=int(offer.get("duration_ticks",s.industry.blessing_ticks))
		r.blessing=s.simulation_ticks+dur
		r.blessing_power=float(offer.get("power",1.2))
		r.blessing_specialty=float(offer.get("specialty_power",1.5))
		return "Segen (+%d%%) für %d Sekunden"%[roundi((r.blessing_power-1.)*100.),dur/10]
	match op:
		"ship":
			for b in sites(s,"shipyard"):
				if not b.get("commission",false):
					b.commission=true
					return "Bau beauftragt. Die Werft fordert Material an."
			return "Eine freie angeschlossene Werft wird benötigt."
		"freight":return launch(s,false)
		"explore":return launch(s,true)
		"monument":return build_monument_stage(s,r)
		"train":
			r.training=not r.training
			return "Beförderungen aktiv" if r.training else "Münzen werden gespart"
	if s.rival()==null:return "Nur im Gefecht verfügbar"
	var other=s.rival()
	if op=="peace":
		var pcount:=int(r.get("peace_count",0))
		var cost:=int(s.industry.peace_coins)*(1+pcount)
		if s.simulation_ticks<int(r.get("peace_cooldown",0)):
			return "Waffenruhe noch %d s gesperrt"%[maxi(1,(int(r.peace_cooldown)-s.simulation_ticks)/10)]
		if s.stock.get("coins",0)<cost:return "%d Münzen benötigt"%cost
		if r.peace>s.simulation_ticks:return "Frieden bereits aktiv"
		if total_soldiers(other)>=maxi(4,total_soldiers(s)*2):
			return "Das Gegenreich lehnt die Waffenruhe aus Stärke ab."
		s.stock.coins-=cost
		r.peace_count=pcount+1
		r.peace=s.simulation_ticks+int(s.industry.peace_ticks)
		r.peace_cooldown=r.peace+int(s.industry.get("peace_cooldown_ticks",3600))
		state(other).peace=other.simulation_ticks+int(s.industry.peace_ticks)
		return "Waffenruhe für %d Sekunden (%d Münzen)"%[s.industry.peace_ticks/10,cost]
	var trade_recipes:={
		"trade":{"give":"grain","give_n":int(s.industry.trade_grain),"take":"stone","take_n":int(s.industry.trade_stone),"label":"Korn gegen Stein"},
		"trade_iron":{"give":s.industry.timber[s.culture],"give_n":4,"take":"iron","take_n":2,"label":"Bauholz gegen Eisen"},
		"trade_coal":{"give":"grain","give_n":4,"take":"coal","take_n":2,"label":"Korn gegen Kohle"},
		"trade_granite":{"give":"coins","give_n":2,"take":"granite","take_n":3,"label":"Münzen gegen Granit"}
	}
	if trade_recipes.has(op):
		if s.simulation_ticks<r.trade:return "Händler unterwegs"
		var tr:Dictionary=trade_recipes[op]
		var g_res:String=tr.give;var g_n:int=tr.give_n
		var t_res:String=tr.take;var t_n:int=tr.take_n
		if s.stock.get(g_res,0)<g_n or other.stock.get(t_res,0)<t_n or not other.has_storage(1,g_res) or other.stock.get(g_res,0)+g_n>other.storage_limit(1) or s.stock.get(t_res,0)+t_n>s.storage_limit(1):
			return "Bestände oder Lagerplatz reichen nicht."
		s.stock[g_res]-=g_n
		other.stock[g_res]=other.stock.get(g_res,0)+g_n
		other.stock[t_res]-=t_n
		s.stock[t_res]=s.stock.get(t_res,0)+t_n
		r.trade=s.simulation_ticks+int(s.industry.trade_ticks)
		return "%d %s gegen %d %s getauscht"%[g_n,g_res,t_n,t_res]
	return ""
