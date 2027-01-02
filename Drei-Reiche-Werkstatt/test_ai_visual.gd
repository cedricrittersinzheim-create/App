extends SceneTree
const Sim=preload("res://simulation.gd")
const AIVisual=preload("res://ai_visual.gd")

func _initialize():call_deferred("run")
func run():
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.set_process(false)
	var s=Sim.new()
	s.setup("river",2026,64)
	for p in s.cells(s.start+Vector2i(-2,-1),Vector2i(14,7)):
		s.tiles[p].trees=0;s.tiles[p].water=false;s.tiles[p].ore="";s.tiles[p].height=0.
	var id:=s.place("geo",s.start+Vector2i(8,1),0)
	assert(id>0)
	var path:Array=[]
	for i in range(9):path.append(s.hq_flag+Vector2i(i,0))
	assert(s.connect_road(path))
	# Test rendering only: no assumption about AI decisions or balance.
	for p in game.sim.tiles:game.sim.tiles[p].seen=false
	var view=AIVisual.new()
	var controller=preload("res://ai_controller.gd").new()
	controller.ai=s
	controller.human=game.sim
	game.sim.buildings[1].garrison=[game.sim.new_soldier()]
	view.setup(game,s,controller)
	assert(view.models.get_child_count()==0 and view.movers.get_child_count()==0 and view.goods.get_child_count()==0)
	view.reveal_preview=true;view.rebuild()
	assert(view.models.get_node_or_null("OpponentBuilding_1")!=null)
	assert(view.models.get_node_or_null("OpponentBuilding_%s"%id)!=null)
	assert(view.models.get_node_or_null("OpponentDirtRoads")!=null)
	assert(view.models.get_node_or_null("OpponentBorder")!=null)
	assert(view.carrier_visuals.size()==1)
	assert(s.shipment(s.hq_flag,s.buildings[id].flag,"wood",1,id)==1)
	view.animate(.05)
	assert(view.goods.get_child_count()==1)
	for i in range(5):s.tick(.1)
	view.animate(.05)
	var carrier=view.carrier_visuals[s.roads[0].carrier_id]
	var carried=carrier.get_node_or_null("Traglast")
	assert(carrier.cargo.visible or (carried!=null and carried.visible and not carried.is_queued_for_deletion()))
	assert(carrier.human!=null and carrier.human.current in ["carry","carry_idle"])
	controller.battles=[{"id":1,"side":2,"path":path,"distance":1.5,"duel":0.0,"units":[{"id":42,"rank":1}],"state":"march","source":path.front(),"target":1}]
	view.animate(.05)
	assert(view.swords.size()==2)
	var actor=view.swords["2_1_42"]
	assert(actor.visible and not actor.cargo.visible)
	controller.battles[0].state="duel";controller.battles[0].duel=.25
	view.animate(.05)
	assert(absf(actor.arms[1].rotation.x+.8)>0.01)
	assert(not view.collect_dynamic_actor_meshes().is_empty())
	view.reveal_preview=false;view.animate(.05)
	assert(not actor.visible)
	controller.battles.clear();view.animate(.05);assert(view.swords.is_empty())
	print("M6_BATTLE_VISUAL_PASS cross-owner marching, duel, fog and removal")
	print("M6_VISUAL_PASS visible HQ, actual construction, road, borders, carrier cargo; fog hides all opponent geometry")
	quit()
