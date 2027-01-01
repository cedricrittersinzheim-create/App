extends SceneTree
const Hex=preload("res://hex_grid.gd")
const Sim=preload("res://simulation.gd")
const AI=preload("res://ai_controller.gd")
func _initialize():call_deferred("run")
func step(player,controller,n:int):
	for i in range(n):player.tick(.1);controller.tick(.1)
func verify(player,controller):
	var a=controller.ai
	for p in a.occupied:
		assert(not player.occupied.has(p) and not player.flags.has(p) and not player.road_cells.has(p))
	for p in a.flags:
		assert(not player.occupied.has(p) and not player.flags.has(p) and not player.road_cells.has(p))
		assert(a.flag_used(p)<=a.flag_capacity())
	for r in a.roads:
		assert(a.flags.has(r.a) and a.flags.has(r.b) and r.cargo.size()<=a.transport_capacity(r))
		for i in range(1,r.path.size()):
			assert(Hex.distance(r.path[i-1],r.path[i])==1)
			assert(not player.flags.has(r.path[i]) and not player.road_cells.has(r.path[i]) and not player.occupied.has(r.path[i]))
	for k in a.stock:
		assert(int(a.stock[k])>=0 and int(a.stock[k])<=a.storage_limit(1))
	for p in a.tiles:
		for key in ["height","water","trees","rock","ore","reserve"]:assert(a.tiles[p][key]==player.tiles[p][key])
func run():
	var player=Sim.new()
	player.setup("river",2026,64)
	var c=AI.new()
	c.setup(player,"hard")
	preload("res://realms.gd").state(player).endless=true
	var previous=0
	for i in range(36):
		# Deliberate demand shock after 90 minutes, not part of live play.
		if i==9:
			previous=c.ai.receipts.size()
			c.ai.stock.boards=0
			c.ai.stock.grain=0
		step(player,c,6000)
		verify(player,c)
		if i==17:
			assert(c.ai.receipts.size()>previous and c.ai.stock.grain>0 and c.ai.stock.boards>0)
			print("RECOVERY_PASS ",previous," -> ",c.ai.receipts.size()," boards ",c.ai.stock.boards," grain ",c.ai.stock.grain)
		print("minutes ",10*(i+1)," buildings ",c.ai.buildings.size()," deliveries ",c.ai.receipts.size()," memory ",OS.get_static_memory_usage())
	print("stock ",c.ai.stock)
	print("queue ",c.ai.flags.values().map(func(queue):return queue.size())," cargos ",c.ai.roads.map(func(road):return road.cargo.size()))
	for site in c.ai.buildings.values():
		if not site.get("paused",false):print(site.type," ",site.get("waiting",{})," pending ",site.pending)
	var saved=c.state().duplicate(true)
	var restored=AI.new()
	var other=Sim.new()
	assert(other.load_state(player.state_dict().duplicate(true)))
	assert(restored.restore(other,saved))
	step(player,c,500)
	step(other,restored,500)
	assert(c.ai.stock==restored.ai.stock and c.ai.receipts==restored.ai.receipts)
	print("LONG_PASS")
	quit()
