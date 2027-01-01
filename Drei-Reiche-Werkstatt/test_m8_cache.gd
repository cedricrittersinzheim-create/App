extends SceneTree
func _initialize():call_deferred("run")
func run():
	var g=load("res://main.tscn").instantiate()
	root.add_child(g);await process_frame
	g.set_process(false)
	var s=g.sim
	var terrain=g.terrain.get_node("SeamlessTerrain")
	var hq=g.structure_cache[1].nodes.back()
	var full:int=g.terrain_build_count
	var decor:int=g.decor_refresh_count
	var statics:int=g.static_rebuild_count
	var begin:=Time.get_ticks_msec()
	for i in range(10):
		s.revision+=1;g.rebuild(false)
	assert(g.terrain.get_node("SeamlessTerrain")==terrain)
	assert(g.structure_cache[1].nodes.back()==hq)
	assert(g.terrain_build_count==full and g.decor_refresh_count==decor and g.static_rebuild_count==statics)
	var cache_ms:=Time.get_ticks_msec()-begin
	var tree:=Vector2i(-1,-1)
	for p in s.tiles:
		if s.tiles[p].seen and s.tiles[p].trees>0:tree=p;break
	assert(tree.x>=0)
	var former:int=g.landscape.tree_data.size()
	s.tiles[tree].trees=0;s.touch_resource(tree);s.revision+=1
	begin=Time.get_ticks_msec();g.rebuild(false);var decor_ms:=Time.get_ticks_msec()-begin
	assert(g.terrain.get_node("SeamlessTerrain")==terrain)
	assert(g.terrain_build_count==full and g.decor_refresh_count==decor+1)
	assert(g.landscape.tree_data.size()<former)
	s.update_fog();g.rebuild(false)
	assert(g.terrain_build_count==full+1)
	assert(g.terrain.get_node("SeamlessTerrain")!=terrain)
	print("M8_CACHE_PASS ten status rebuilds=",cache_ms," ms; actual tree removed using decor-only update=",decor_ms," ms; full ground only for fog. Models preserved.")
	quit()
