extends RefCounted
const Hex=preload("res://hex_grid.gd")
const SITES=["house","storage","port","shipyard","shrine"]
static func state(s)->Dictionary:
	var h:Dictionary=s.buildings[1]
	if not h.has("realm"):
		h.realm={"people":0,"ships":0,"voyage":{},"blessing":0,"peace":0,"allies":false,"result":"","message":"","training":true,"settlements":[],"trade":0}
	return h.realm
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
static func tick(s):
	var r=state(s)
	var homes:int=sites(s,"house").size()
	r.people=mini(homes*int(s.industry.residents_per_home),int(r.people)+(1 if s.simulation_ticks%int(s.industry.growth_ticks)==0 else 0))
	for depot in sites(s,"storage"):
		for res in ["boards","stone"]:
			if s.stock.get(res,0)>s.industry.depot_target:s.order(depot,res,int(s.industry.depot_target))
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
	if b.type=="storage" or res not in ["boards","stone"]:return 0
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
	elif v.target==0 and s.territory(v.land)==0 and not s.foreign_occupied(v.land) and not s.flags.has(v.land) and not s.occupied.has(v.land) and s.tiles[v.land].trees==0 and not s.job_claims.has(v.land):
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
		var base=sites(s,"port")[0]
		base.pending[timber]=base.pending.get(timber,0)+v.cargo
		r.message="Anlandung gescheitert. Ladung zurückgegeben."
	else:
		var origin=sites(s,"port")
		if origin.is_empty():return
		var b=origin[0]
		b.pending[timber]=b.pending.get(timber,0)+v.cargo
		r.message="Ziel blockiert. Fracht zurückgegeben."
	r.ships+=1
	r.voyage={}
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
		r.blessing=s.simulation_ticks+int(s.industry.blessing_ticks)
		return "Segen für %d Sekunden"%(s.industry.blessing_ticks/10)
	match op:
		"ship":
			for b in sites(s,"shipyard"):
				if not b.get("commission",false):
					b.commission=true
					return "Bau beauftragt. Die Werft fordert Material an."
			return "Eine freie angeschlossene Werft wird benötigt."
		"freight":return launch(s,false)
		"explore":return launch(s,true)
		"train":
			r.training=not r.training
			return "Beförderungen aktiv" if r.training else "Münzen werden gespart"
	if s.rival()==null:return "Nur im Gefecht verfügbar"
	var other=s.rival()
	if op=="peace":
		if s.stock.get("coins",0)<s.industry.peace_coins:return "%d Münzen benötigt"%s.industry.peace_coins
		if r.peace>s.simulation_ticks:return "Frieden bereits aktiv"
		s.stock.coins-=int(s.industry.peace_coins)
		r.peace=s.simulation_ticks+int(s.industry.peace_ticks)
		state(other).peace=other.simulation_ticks+int(s.industry.peace_ticks)
		return "Waffenruhe für %d Sekunden"%(s.industry.peace_ticks/10)
	if op=="trade":
		if s.simulation_ticks<r.trade:return "Händler unterwegs"
		var grain:=int(s.industry.trade_grain)
		var stone:=int(s.industry.trade_stone)
		if s.stock.get("grain",0)<grain or other.stock.get("stone",0)<stone or not other.has_storage(1,"grain") or other.stock.get("grain",0)+grain>other.storage_limit(1) or s.stock.get("stone",0)+stone>s.storage_limit(1):return "Bestände oder Lagerplatz reichen nicht."
		s.stock.grain-=grain
		other.stock.grain=other.stock.get("grain",0)+grain
		other.stock.stone-=stone
		s.stock.stone=s.stock.get("stone",0)+stone
		r.trade=s.simulation_ticks+int(s.industry.trade_ticks)
		return "%d Korn gegen %d Stein getauscht"%[grain,stone]
	return ""
