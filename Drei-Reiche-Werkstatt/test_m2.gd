extends SceneTree
const Hex=preload("res://hex_grid.gd")
const Sim=preload("res://simulation.gd")
var s=Sim.new()
func _initialize():call_deferred("run")
func step(n:int):
	for i in range(n):s.tick(.1)
func invariant():
	var ids:Dictionary={}
	var actual_reserved:Dictionary={}
	var carriers:Dictionary={}
	var animals:Dictionary={}
	for p in s.flags:
		assert(s.flag_used(p)<=s.flag_capacity())
		for q in s.flags[p]:
			assert(q.n==1 and not ids.has(q.id) and q.reserved==null)
			ids[q.id]=true
	for r in s.roads:
		assert(not carriers.has(r.carrier_id))
		carriers[r.carrier_id]=true
		if r.animal_id>0:
			assert(not animals.has(r.animal_id));animals[r.animal_id]=true
		assert(r.cargo.size()<=s.transport_capacity(r))
		for q in r.cargo:
			assert(q.n==1 and not ids.has(q.id))
			ids[q.id]=true
			if q.reserved!=null:actual_reserved[q.reserved]=int(actual_reserved.get(q.reserved,0))+1
	for p in s.flags:assert(int(s.reserved.get(p,0))==int(actual_reserved.get(p,0)))
	for id in s.receipts:
		assert(not ids.has(id));ids[id]=true
	assert(ids.size()==s.next_parcel_id-1)
	assert(animals.size()+s.animals_available==int(s.rules.animal_stock))
func fixture()->int:
	s.setup("alpine",2026,64)
	for p in s.cells(s.start+Vector2i(-2,-1),Vector2i(14,7)):
		s.tiles[p].trees=0;s.tiles[p].water=false;s.tiles[p].ore="";s.tiles[p].height=0.
	var id:int=s.place("geo",s.start+Vector2i(8,1),0)
	assert(id>0)
	s.buildings[id].done=true;s.buildings[id].occupied=true
	var path:Array=[]
	for i in range(9):path.append(s.hq_flag+Vector2i(i,0))
	assert(s.connect_road(path))
	return id
func snapshot(c:String):
	var data:Dictionary={"culture":c,"start":[s.start.x,s.start.y],"tiles":[],"buildings":[],"roads":[],"flags":[],"stock":s.stock}
	for p in s.tiles:
		if Hex.distance(p,s.start)>17:continue
		var t:Dictionary=s.tiles[p].duplicate();t.p=[p.x,p.y];data.tiles.append(t)
	for b in s.buildings.values():
		var q:Dictionary=b.duplicate()
		q.p=[b.p.x,b.p.y];q.size=[b.size.x,b.size.y];q.flag=[b.flag.x,b.flag.y];data.buildings.append(q)
	for r in s.roads:
		var path:Array=[]
		for p in r.path:path.append([p.x,p.y])
		data.roads.append({"path":path,"t":r.t,"cargo":r.cargo.map(func(q):return {"id":q.id,"res":q.res}),"uses":r.uses,"paved":r.paved,"animal_id":r.animal_id,"dir":r.dir,"state":r.state})
	for p in s.flags:data.flags.append({"p":[p.x,p.y],"goods":s.flags[p].map(func(q):return {"id":q.id,"res":q.res}),"reserved":s.reserved.get(p,0)})
	var f:=FileAccess.open("res://snapshot-"+c+".json",FileAccess.WRITE);f.store_string(JSON.stringify(data))
func run():
	# Authentic full flag with seven local goods plus an intermediate unit reserved by a carrier.
	var id:=fixture()
	var a:Vector2i=s.hq_flag
	var c:Vector2i=s.buildings[id].flag
	var b:Vector2i=s.roads[0].path[4]
	assert(s.add_flag(b))
	assert(s.shipment(a,b,"wood",1,id)==0) # no wrong-destination inventory credit
	var cap:int=s.flag_capacity()
	assert(s.shipment(b,c,"stone",cap+4,id)==cap-1)
	assert(s.shipment(b,c,"wood",1,id)==0)
	assert(s.shipment(a,c,"boards",2,id)==2)
	var upstream:Dictionary=s.roads[0]
	# Contract test: temporarily hold downstream carrier without modifying stock or buffers.
	s.advance_road(upstream,0,.1)
	assert(s.flag_used(b)==cap and s.reserved[b]==1)
	assert(upstream.cargo.size()==1)
	invariant()
	for i in range(100):s.advance_road(upstream,0,.1)
	assert(s.flags[b].size()==cap and s.reserved[b]==0)
	assert(upstream.state=="waiting_departure")
	assert(s.flags[a].size()==1)
	invariant()
	print("PASS full flag 8/8; actual reservation and waiting carrier, admission refused; wrong destination rejected")
	snapshot("congested")
	# Bidirectional traffic + free downstream carrier. Every accepted unit reaches a real destination.
	assert(s.shipment(c,a,"grain",5,1)==5)
	for i in range(2500):
		s.tick(.1);invariant()
		var expected_receipts:int=(cap-1)+2+5
		if s.receipts.size()==expected_receipts:break
	assert(s.receipts.size()==(cap-1)+2+5)
	assert(s.buildings[id].stock.stone==cap-1 and s.buildings[id].stock.boards==2 and s.stock.grain==13)
	assert(s.flags[a].is_empty() and s.flags[b].is_empty() and s.flags[c].is_empty())
	print("PASS resume full-flag bottleneck; 14/14 unique final receipts, bidirectional, no overflow")
	# Weighted A* on independently configured real hex graph (longer, efficient route wins after upgrade).
	s.setup("river",2026,64)
	var p0:Vector2i=s.start+Vector2i(-5,3)
	var p1:=p0+Vector2i(4,0)
	var p2:=p0+Vector2i(0,2)
	var p3:=p1+Vector2i(0,2)
	# controlled flat graph cells; HQ remains in test world.
	for p in Hex.range_cells(p0,7):
		if s.tiles.has(p) and not s.occupied.has(p) and not s.flags.has(p):
			s.tiles[p].trees=0;s.tiles[p].water=false;s.tiles[p].ore="";s.tiles[p].height=0.
	# Avoid HQ occupancy by direct fixture registration of graph nodes and adjacent road paths.
	for p in [p0,p1,p2,p3]:s.flags[p]=[];s.reserved[p]=0
	for ends in [[p0,p1],[p0,p2],[p2,p3],[p3,p1]]:
		var path:Array=[ends[0]]
		var current:Vector2i=ends[0]
		while current!=ends[1]:
			for d in Hex.DIRS:
				if Hex.distance(current+d,ends[1])<Hex.distance(current,ends[1]):
					current+=d;path.append(current);break
		s.roads.append(s.new_road(path));s.graph.add_edge(s.roads.size()-1,s.roads.back())
		for q in path.slice(1,path.size()-1):s.road_cells[q]=s.roads.size()-1
	assert(s.route(p0,p1)==[0])
	var search:int=s.graph.searches
	assert(s.route(p0,p1)==[0] and s.graph.searches==search and s.graph.hits>0)
	# Apply actual update method after traffic threshold (isolated graph weighting fixture).
	for i in [1,2,3]:
		s.roads[i].uses=int(s.rules.pave_units)
		s.update_upgrades(s.roads[i])
	# Paving alone may not beat the 4-unit direct edge. Last animals make alternate route efficient.
	for i in [1,2]:
		s.roads[i].uses=int(s.rules.animal_units)
		s.update_upgrades(s.roads[i])
	var route:Array=s.route(p0,p1)
	assert(route==[1,2,3])
	assert(s.animals_available==0)
	var revision:int=s.graph.revision
	assert(s.add_flag(s.roads[2].path[2]))
	assert(s.graph.revision>revision)
	var routed:Array=s.route(p0,p1)
	# Animal capacity transferred with original carrier; recomputation may choose direct shortest cost.
	assert(not routed.is_empty())
	var cursor:=p0
	for e in routed:
		var r:Dictionary=s.roads[e]
		assert(r.a==cursor or r.b==cursor);cursor=r.b if r.a==cursor else r.a
	assert(cursor==p1)
	print("PASS weighted A* picks longer faster animal route, cache hit, upgrade + split invalidation")
	# 1000 actual section state machines on adjacent axial graph, workload is isolated from map ownership.
	s.setup("alpine",2026,128)
	s.flags.clear();s.reserved.clear();s.roads.clear();s.road_cells.clear();s.graph.reset()
	var points:Array=[]
	for y in range(25):
		for x in range(40):
			var q:=Vector2i(x+4,y+4)
			points.append(q);s.flags[q]=[];s.reserved[q]=0
	s.hq_flag=points[0]
	s.buildings[1].flag=s.hq_flag
	for y in range(25):
		for x in range(40):
			var i:=y*40+x
			if i==0:continue
			var prev:int=i-1 if x>0 else i-40
			var road:=s.new_road([points[prev],points[i]])
			s.roads.append(road);s.graph.add_edge(s.roads.size()-1,road)
	# one extra diagonal connection, 1000 total sections.
	var extra:=s.new_road([points[1],points[40]])
	s.roads.append(extra);s.graph.add_edge(s.roads.size()-1,extra)
	assert(s.roads.size()==1000)
	var start:=Time.get_ticks_msec()
	for i in range(1,points.size()):assert(s.shipment(points[i],s.hq_flag,"wood",1,1)==1)
	var setup_ms:=Time.get_ticks_msec()-start
	start=Time.get_ticks_msec()
	for i in range(200):s.tick(.1)
	var tick_ms:=Time.get_ticks_msec()-start
	invariant()
	print("BENCH 1000 sections, 999 real units, route admissions ms=",setup_ms," 200 ticks ms=",tick_ms," receipts=",s.receipts.size()," cache hits=",s.graph.hits," searches=",s.graph.searches)
	# Actual game-state snapshot for animal + flag stacks; re-use real producer-independent fixture.
	id=fixture()
	a=s.hq_flag;c=s.buildings[id].flag
	var remaining:=36
	for i in range(5000):
		if remaining>0:remaining-=s.shipment(a,c,"boards",remaining,id)
		s.tick(.1)
		if s.receipts.size()==36:break
	assert(remaining==0 and s.receipts.size()==36 and s.roads[0].animal_id>0)
	assert(s.shipment(a,c,"stone",7,id)==7)
	assert(s.shipment(c,a,"wood",7,1)==7)
	# Wait until two loaded units are visibly in transit while piles remain at flags.
	for i in range(120):
		s.tick(.1)
		if s.roads[0].cargo.size()==2 and s.roads[0].t>0.15 and s.roads[0].t<.85:break
	assert(s.roads[0].cargo.size()==2)
	invariant()
	snapshot("alpine")
	print("PASS actual visual state: last animal, two individual loads, queued flag stacks")
	print("M2_LOGISTICS_PASS")
	quit()
