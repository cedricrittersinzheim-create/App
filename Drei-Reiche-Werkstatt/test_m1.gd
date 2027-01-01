extends SceneTree
const Hex=preload("res://hex_grid.gd")
const Sim=preload("res://simulation.gd")
const Landscape=preload("res://landscape.gd")

func _initialize():call_deferred("run")

func run():
	var start_ms:=Time.get_ticks_msec()
	for n in [64,128]:
		for seed in range(1,31):
			var first:int=0
			for c in ["alpine","highland","river"]:
				var s=Sim.new()
				s.setup(c,seed,n)
				assert(s.tiles.size()==n*n and s.flags.has(s.hq_flag))
				var fingerprint:int=hash(s.tiles)
				if c=="alpine":first=fingerprint
				else:assert(first==fingerprint)
				assert(s.building_cells(s.buildings[1]).size()==4)
		print("PASS 30 shared seeds × 3 cultures ",n,"x",n)
	print("GENERATION_180_MAPS_MS ",Time.get_ticks_msec()-start_ms)
	var giant=Sim.new()
	var t0:=Time.get_ticks_msec()
	giant.setup("alpine",2026,256)
	assert(giant.tiles.size()==65536 and giant.flags.has(giant.hq_flag))
	print("GENERATION_256_MS ",Time.get_ticks_msec()-t0)
	for p in [Vector2i.ZERO,Vector2i(30,40),Vector2i(-7,12)]:
		assert(Hex.cell(Hex.world(p))==p)
		var neighbors:=Hex.range_cells(p,1)
		assert(neighbors.size()==7)
		for d in Hex.DIRS:
			assert(Hex.distance(p,p+d)==1)
			assert(is_equal_approx(Hex.world(p).distance_to(Hex.world(p+d)),1.))
			assert(Hex.rotate(d,6)==d)
		for i in range(6):
			# Shared corner belongs to neighboring hex across side i.
			assert(Hex.corner_key(p,i)==Hex.corner_key(p+Hex.DIRS[i],i+2))
	print("PASS shared corner lattice and equal six-neighbor distances")
	var cases:Dictionary={"flag":0,"small":0,"medium":0,"large":0,"mine":0}
	for seed in range(1,11):
		var fixture=Sim.new()
		fixture.setup("alpine",seed,64)
		for type in ["flag","well","sawmill","farm","coal"]:
			var cls:String=fixture.build_class(type)
			var anchor:Vector2i=fixture.start+Vector2i(-5,3)
			for scenario in range(10):
				for p in Hex.range_cells(anchor,5):
					if fixture.tiles.has(p) and not fixture.occupied.has(p) and not fixture.flags.has(p):
						fixture.tiles[p].height=0.;fixture.tiles[p].water=false;fixture.tiles[p].trees=0;fixture.tiles[p].ore="";fixture.tiles[p].known=false
				var rot:int=(seed+scenario)%6
				var entry:Vector2i=anchor if type=="flag" else fixture.footprint(type,anchor,rot).flag
				if type=="coal":fixture.tiles[anchor].ore="coal";fixture.tiles[anchor].known=true
				var target:=anchor
				match scenario:
					1:fixture.tiles[anchor].water=true
					2:fixture.tiles[entry].water=true
					3:fixture.tiles[anchor].trees=1
					4:fixture.occupied[anchor]=999
					5:target=Vector2i(0,0)
					6:fixture.tiles[anchor].height=1.5
					7:
						if type=="coal":fixture.tiles[anchor].known=false
						else:fixture.tiles[anchor].ore="gold"
					8:
						var steep:=anchor+Hex.DIRS[4]
						fixture.tiles[steep].height=2.
					9:fixture.tiles[anchor].height=.2
				var result:Dictionary=fixture.suitability(type,target,rot)
				assert(result.class==cls)
				var expected:bool=scenario in [0,9]
				if result.valid!=expected:print("CLASS_FAIL ",seed," ",type," ",scenario," ",result)
				assert(result.valid==expected)
				if scenario==4:fixture.occupied.erase(anchor)
				cases[cls]+=1
	for cls in cases:assert(cases[cls]==100)
	print("PASS 500 deterministic placement cases: ",cases)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.set_process(false)
	var s=game.sim
	assert(s.flags.has(s.hq_flag))
	for rot in range(6):
		var fp:Dictionary=s.footprint("farm",s.start,rot)
		assert(fp.cells.size()==6 and not fp.cells.has(fp.flag))
		var unique:Dictionary={}
		var entrance_adjacent:=false
		for p in fp.cells:
			unique[p]=true
			if Hex.distance(p,fp.flag)==1:entrance_adjacent=true
		assert(unique.size()==6 and entrance_adjacent)
		assert(s.footprint("farm",s.start,rot+6).cells==fp.cells)
	# controlled slope class fixture (terrain rules, not an actual new save).
	var anchor:Vector2i=s.start+Vector2i(-5,3)
	for p in Hex.range_cells(anchor,5):
		if s.tiles.has(p) and not s.occupied.has(p) and not s.flags.has(p):
			s.tiles[p].height=0.;s.tiles[p].water=false;s.tiles[p].trees=0;s.tiles[p].ore=""
	assert(s.placement("well",anchor,0)=="")
	assert(s.placement("farm",anchor,0)=="")
	s.tiles[anchor].height=.7
	assert(s.placement("well",anchor,0)=="")
	assert(s.placement("farm",anchor,0)!="")
	s.tiles[anchor].height=0.
	var entrance:Vector2i=s.footprint("well",anchor,0).flag
	s.tiles[entrance].water=true
	assert("Wasser" in s.placement("well",anchor,0))
	s.tiles[entrance].water=false
	s.tiles[anchor].ore="coal"
	s.tiles[anchor].known=false
	assert("erkundetes" in s.placement("coal",anchor,0))
	s.tiles[anchor].known=true
	assert(s.placement("coal",anchor,0)=="")
	assert(s.placement("well",Vector2i(-1,0),0)!="")
	print("PASS six rotations, unique footprints, valid entrance, class slope, water, ore discovery and bounds")
	# Reset unmodified world; test actual triangulated surface and view ray.
	game.reset_world("alpine",2026,64)
	t0=Time.get_ticks_msec()
	game.rebuild()
	print("MESH64_REBUILD_MS ",Time.get_ticks_msec()-t0)
	assert(game.landscape.ground_vertex_count(game.terrain)==64*64*18)
	var picked:=0
	var tested:=0
	for index in range(24):
		var yaw:float=index*TAU/24.
		for zoom in [10.,34.,90.]:
			game.yaw=yaw
			game.zoom=zoom
			game.update_camera()
			for p in Hex.range_cells(game.sim.start,2).slice(0,10):
				var center:=Hex.world(p)
				var h:float=game.landscape.sample(center.x,center.y)
				var pos:=Vector3(center.x,h,center.y)
				var mouse:Vector2=game.camera.unproject_position(pos)
				if not game.get_viewport().get_visible_rect().has_point(mouse):continue
				tested+=1
				var actual:Vector2i=game.pick(mouse)
				if actual==p:picked+=1
				elif tested-picked<6:print("PICK_MISS ",p," -> ",actual," screen ",mouse," yaw ",yaw," zoom ",zoom)
	print("PICK_RESULT ",picked,"/",tested," viewport ",game.get_viewport().get_visible_rect())
	assert(tested==720 and float(picked)/tested>=.99)
	print("PASS actual camera projected center picking ",picked,"/",tested)
	# Arbitrary interior points on each rendered triangle also hit exact expected cell.
	for p in Hex.range_cells(game.sim.start,4):
		var w:=Hex.world(p)
		for i in range(6):
			var a:=Hex.corner_world(p,i);var b:=Hex.corner_world(p,i+1)
			var pos:=w*.4+a*.3+b*.3
			var h:float=game.landscape.sample(pos.x,pos.y)
			assert(game.landscape.ray_pick(Vector3(pos.x,h+5,pos.y),Vector3.DOWN)==p)
	print("PASS six triangle interiors via ray")
	t0=Time.get_ticks_msec()
	game.reset_world("river",2026,128)
	print("MESH128_SETUP_AND_SCENE_MS ",Time.get_ticks_msec()-t0)
	assert(game.landscape.ground_vertex_count(game.terrain)==128*128*18)
	t0=Time.get_ticks_msec()
	for i in range(1000):game.sim.tick(.1)
	print("SIM_1000_TICKS_HQ_ONLY_MS ",Time.get_ticks_msec()-t0)
	t0=Time.get_ticks_msec()
	game.reset_world("alpine",2026,256)
	print("MESH256_SETUP_AND_SCENE_MS ",Time.get_ticks_msec()-t0)
	assert(game.landscape.ground_vertex_count(game.terrain)==256*256*18)
	print("M1_HEX_PASS")
	quit()
