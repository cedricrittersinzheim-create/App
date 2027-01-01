extends SceneTree
const R=preload("res://realms.gd")
const S=preload("res://simulation.gd")
const A=preload("res://ai_controller.gd")
func _initialize():call_deferred("run")
func run():
	for culture in ["alpine","river","highland"]:check_coast(culture)
	print("COAST_PASS")
	quit()
func check_coast(culture):
	var s=S.new()
	s.setup(culture,707,64)
	var a=A.new()
	a.ai=s
	for p in s.tiles:
		var q:Vector2i=p-s.start
		if abs(q.x)<20 and abs(q.y)<16:
			s.tiles[p].trees=0
			s.tiles[p].rock=false
			s.tiles[p].ore=""
			s.tiles[p].height=0.
			s.tiles[p].water=q.y<=-4
	for k in ["boards","stone","iron","grain","clay","brick","wood"]:s.stock[k]=70
	if culture=="river":s.stock.boards=0
	for k in ["house","storage","port","shipyard","shrine","port"]:
		assert(a.try_build(k),k)
		for j in 1600:s.tick(.1)
		var b=s.buildings.values().back()
		print(k," ",b.done," ",b.stock)
		assert(b.done)
	assert(R.state(s).people==8)
	assert(R.command(s,"bless").begins_with("Segen"))
	print(R.command(s,"ship"))
	for j in 2400:s.tick(.1)
	assert(R.state(s).ships==1)
	print(R.command(s,"freight"))
	assert(not R.state(s).voyage.is_empty())
	for j in 500:s.tick(.1)
	print(R.command(s,"explore"))
	assert(not R.state(s).voyage.is_empty())
	var other=S.new()
	assert(other.load_state(s.state_dict().duplicate(true)))
	for j in 900:
		s.tick(.1)
		other.tick(.1)
	assert(R.state(s)==R.state(other))
	assert(R.state(s).settlements.size()==1)
	assert(s.owned(R.state(s).settlements.front()))
	var dest=R.state(s).settlements.front()
	assert(s.flags.has(dest) and not s.route(s.hq_flag,dest).is_empty())
	var ferry=s.roads.back()
	assert(ferry.ferry)
	var old=s.stock.stone
	assert(s.shipment(dest,s.hq_flag,"stone",1,1)==1)
	for j in 1400:s.tick(.1)
	assert(s.stock.stone==old+1)
	print("Route ",culture," ",s.industry.timber[culture])
