extends SceneTree
const Hex=preload("res://hex_grid.gd")
const Sim=preload("res://simulation.gd")
const AI=preload("res://ai_controller.gd")
func _initialize():call_deferred("run")
func step(p,c,n:int):
	for i in range(n):p.tick(.1);c.tick(.1)
func build_near(s,helper,type:String,target:Vector2i)->int:
	var candidates:=Hex.range_cells(s.start,10)
	candidates.sort_custom(func(a,b):return Hex.distance(a,target)<Hex.distance(b,target))
	for p in candidates:
		for rot in range(6):
			if s.placement(type,p,rot)!="":continue
			var fp:Dictionary=s.footprint(type,p,rot)
			var path:Array=helper.route_to_network(fp.flag,fp.cells)
			if not path.is_empty():
				var id:int=s.place(type,p,rot)
				assert(id>0 and s.connect_road(path))
				return id
	return -1
func run():
	var p=Sim.new();p.setup("river",2026,64)
	var c=AI.new();c.setup(p,"easy")
	c.settings=c.settings.duplicate(true);c.settings.interval=1000000.0
	var ap:int=build_near(c.ai,c,"tower",c.ai.start+Vector2i(6,4))
	var helper=AI.new();helper.ai=p
	var hp:int=build_near(p,helper,"tower",p.start+Vector2i(-7,-3))
	assert(ap>0 and hp>0)
	# Single veteran duel even with the larger towers.
	p.stock.soldier=1
	c.ai.stock.soldier=1
	p.stock.coins=1
	step(p,c,3500)
	var a:Dictionary=c.ai.buildings[ap];var h:Dictionary=p.buildings[hp]
	assert(a.done and a.occupied and h.done and h.occupied and h.garrison[0].rank==2)
	assert(p.tiles[a.p].seen and c.ai.tiles[h.p].seen)
	var target:Vector2i=a.p
	assert(c.launch(1,hp,ap)=="")
	assert(c.battles.size()==1 and not h.occupied)
	step(p,c,10)
	assert(c.battles[0].distance>0)
	# Exact save while cross-owner march, then both replay and compare outcome.
	var extra={"opponent":c.state()}
	assert(p.save_game("user://m6-crossbattle.save",extra))
	var p2=Sim.new();assert(p2.load_game("user://m6-crossbattle.save"))
	var c2=AI.new();assert(c2.restore(p2,p2.saved_extras.opponent))
	step(p,c,1500);step(p2,c2,1500)
	assert(c.battles.is_empty() and c.events.back().type=="capture" and a.captured)
	assert(p.enemy_posts.has(target) and p.enemy_posts[target].owner==1)
	assert(p.territory(target)==1 and c.ai.territory(target)==2)
	assert(p.owned(a.flag) and c.ai.owned(c.ai.start))
	assert(p.enemy_posts[target].approach.size()>1)
	for cell in p.enemy_posts[target].approach:
		assert(p.owned(cell) and c.ai.territory(cell)==2 and p.tiles[cell].seen)
	for cell in Hex.range_cells(target,10):
		if p.tiles.has(cell):assert(p.tiles[cell].seen)
	assert(p.enemy_posts[target].garrison[0].hp<100)
	assert(c.events==c2.events and p.stock==p2.stock and c.ai.stock==c2.ai.stock)
	assert(p.enemy_posts==p2.enemy_posts and c.ai.buildings==c2.ai.buildings)
	print("PASS two real built towers and two actual supplied soldiers, rank coin, cross-owner march, capture and deterministic mid-march replay")
	quit()
