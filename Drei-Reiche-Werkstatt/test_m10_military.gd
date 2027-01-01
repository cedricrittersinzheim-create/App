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
	# Single defender for the reserve and duplicate-order scenario.
	c.ai.stock.soldier=1
	p.stock.coins=1
	step(p,c,3500)
	var a:Dictionary=c.ai.buildings[ap];var h:Dictionary=p.buildings[hp]
	assert(a.done and a.occupied and h.done and h.occupied and h.garrison[0].rank==2)
	assert(p.tiles[a.p].seen and c.ai.tiles[h.p].seen)
	if h.garrison.size()==1:
		h.garrison.append({"id":999,"rank":1})
	var total:int=h.garrison.size()
	assert(c.launch(1,hp,ap,1)=="")
	assert(h.occupied and h.garrison.size()==total-1)
	assert(c.battles.size()==1 and c.battles.front().units.size()==1)
	assert(c.launch(1,hp,ap,1)!="")
	assert(h.garrison.size()==total-1)
	step(p,c,1500)
	assert(c.battles.is_empty() and c.events.back().type=="capture")
	var backup=build_near(c.ai,c,"guardhut",c.ai.start+Vector2i(-4,1))
	assert(backup>0)
	var guard=c.ai.buildings[backup]
	guard.done=true
	guard.garrison=[c.ai.new_soldier(2),c.ai.new_soldier(2)]
	guard.occupied=true
	c.settings.aggression=true
	c.consider_attack()
	assert(c.battles.size()==1 and c.battles[0].reclaim)
	c.advance_battles(60.)
	c.advance_battles(60.)
	assert(not a.get("captured",false) and a.occupied and not p.enemy_posts.has(a.p))
	print("RETAKE_PASS AI counterattack")
	print("M10_MILITARY_PASS attack with reserve, duplicate refused, capture")
	quit()
