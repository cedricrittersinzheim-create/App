extends SceneTree
const Hex=preload("res://hex_grid.gd")
const Sim=preload("res://simulation.gd")
var s=Sim.new()
var max_load:=0
func _initialize():call_deferred("run")
func step(n:float):
	for i in range(roundi(n*10)):
		s.tick(.1)
		for r in s.roads:max_load=maxi(max_load,r.cargo.size())
func fixture(c:String)->int:
	s.setup(c,2026,64)
	max_load=0
	for p in s.cells(s.start+Vector2i(-2,-1),Vector2i(13,7)):
		s.tiles[p].trees=0;s.tiles[p].water=false;s.tiles[p].ore="";s.tiles[p].height=0.
	var id:int=s.place("geo",s.start+Vector2i(8,1),0)
	assert(id>0)
	s.buildings[id].done=true;s.buildings[id].occupied=true
	var path:Array=[]
	for i in range(9):path.append(s.hq_flag+Vector2i(i,0))
	assert(s.connect_road(path))
	return id
func send_goods(id:int,n:int,reverse:bool=false):
	var b:Dictionary=s.buildings[id]
	var left:=n
	var guard:=0
	while left>0 and guard<20000:
		var sent:int=s.shipment(b.flag if reverse else s.hq_flag,s.hq_flag if reverse else b.flag,"fixture",left,1 if reverse else id)
		if not reverse:b.requested.fixture=int(b.requested.get("fixture",0))+sent
		left-=sent
		if left>0:step(.5)
		guard+=1
	assert(left==0)
func drain():
	var i:=0
	while s.receipts.size()<s.next_parcel_id-1 and i<20000:
		step(.1);i+=1
	assert(s.receipts.size()==s.next_parcel_id-1)
func conservation():
	var ids:Dictionary={}
	for p in s.flags:
		assert(s.flag_used(p)<=s.flag_capacity())
		for parcel in s.flags[p]:
			assert(parcel.n==1 and not ids.has(parcel.id));ids[parcel.id]=true
	for r in s.roads:
		assert(r.cargo.size()<=s.transport_capacity(r))
		for parcel in r.cargo:
			assert(parcel.n==1 and not ids.has(parcel.id));ids[parcel.id]=true
	for id in s.receipts:
		assert(not ids.has(id));ids[id]=true
	assert(ids.size()==s.next_parcel_id-1)
func run():
	for c in ["alpine","highland","river"]:
		var id:=fixture(c)
		send_goods(id,20)
		drain()
		assert(s.buildings[id].stock.fixture==20 and s.roads[0].uses==20)
		assert(s.roads[0].paved==(c!="highland"))
		assert(max_load==1 and s.transport_capacity(s.roads[0])==1)
		var total:int=int(s.rules.animal_units)+12
		send_goods(id,total-20)
		drain()
		assert(s.buildings[id].stock.fixture==total)
		assert(s.roads[0].animal_id>0 and max_load==int(s.rules.animal_capacity))
		assert(s.animals_available==int(s.rules.animal_stock)-1)
		conservation()
		print("PASS: ",c," traffic=",total," paved=",s.roads[0].paved," one without animal, team cap=",max_load)
	# Existing paved split keeps actual original carrier + animal physically.
	var id:=fixture("river")
	send_goods(id,36);drain()
	send_goods(id,6)
	while s.roads[0].cargo.is_empty():step(.1)
	var old:Dictionary=s.roads[0].duplicate(true)
	var cut:=4
	assert(s.add_flag(old.path[cut]))
	var keeper:Dictionary=s.roads[0] if s.roads[0].carrier_id==old.carrier_id else s.roads[1]
	assert(keeper.animal_id==old.animal_id and keeper.cargo.map(func(q):return q.id)==old.cargo.map(func(q):return q.id))
	assert(s.roads[0].paved and s.roads[1].paved)
	conservation();drain();conservation()
	print("PASS animal, upgrade and unit identities preserved at split")
	# Route on upstream edge remains in flight while downstream edge is split again.
	id=fixture("alpine")
	assert(s.add_flag(s.roads[0].path[4]))
	send_goods(id,7);step(.8)
	assert(not s.roads[0].cargo.is_empty())
	assert(s.add_flag(s.roads[1].path[2]))
	conservation();drain()
	assert(s.buildings[id].stock.fixture==7)
	print("PASS downstream split reroutes single units still traveling upstream")
	for reverse in [false,true]:
		id=fixture("river")
		send_goods(id,4,reverse)
		send_goods(id,5,not reverse)
		var guard:=0
		while (s.roads[0].cargo.is_empty() or (s.roads[0].dir<0)!=reverse) and guard<200:
			step(.1);guard+=1
		assert(guard<200 and not s.roads[0].cargo.is_empty())
		old=s.roads[0].duplicate(true)
		var old_pos:float=old.t*(old.path.size()-1)
		assert(s.add_flag(old.path[cut]))
		keeper=s.roads[0] if s.roads[0].carrier_id==old.carrier_id else s.roads[1]
		var new_pos:float=keeper.t*(keeper.path.size()-1)+(cut if keeper.carrier_id==s.roads[1].carrier_id else 0)
		assert(absf(old_pos-new_pos)<.001)
		conservation()
		var save_path:="user://m2-regression.save"
		assert(s.save_game(save_path))
		var restored=Sim.new();assert(restored.load_game(save_path))
		assert(restored.roads==s.roads and restored.flags==s.flags and restored.reserved==s.reserved and restored.stock==s.stock)
		for i in range(2000):
			s.tick(.1);restored.tick(.1)
		assert(s.roads==restored.roads and s.flags==restored.flags and s.stock==restored.stock and s.buildings==restored.buildings and s.receipts==restored.receipts and s.reserved==restored.reserved and s.next_parcel_id==restored.next_parcel_id)
		conservation();assert(s.receipts.size()==9)
		print("PASS split reverse=",reverse," carrier position + exact 2000-tick save/reload")
	# Actual garrison transport expands Hex ownership.
	s.setup("alpine",2026,64)
	for p in s.cells(s.start+Vector2i(-2,-1),Vector2i(14,7)):
		s.tiles[p].trees=0;s.tiles[p].ore="";s.tiles[p].water=false;s.tiles[p].height=0.
	var tower:int=s.place("tower",s.start+Vector2i(8,1),0)
	assert(tower>0)
	var path:Array=[]
	for i in range(9):path.append(s.hq_flag+Vector2i(i,0))
	assert(s.connect_road(path))
	var outside:Vector2i=s.start+Vector2i(13,1)
	var original:Array=s.border_segments()
	assert(not s.owned(outside))
	step(300)
	assert(s.buildings[tower].occupied and s.owned(outside) and s.border_segments()!=original)
	print("PASS physical one-unit soldier garrison and territory")
	print("GAMEPLAY03_M2_PASS")
	quit()
