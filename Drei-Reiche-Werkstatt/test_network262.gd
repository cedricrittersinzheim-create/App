extends "res://test_m2.gd"
func run():
	for seed_id in range(12):
		var rng:=RandomNumberGenerator.new()
		rng.seed=1234+seed_id
		var id:=fixture()
		var a:Vector2i=s.hq_flag
		var c:Vector2i=s.buildings[id].flag
		for i in range(650):
			if i%30==0:
				s.shipment(a,c,"boards",rng.randi_range(1,3),id)
				s.shipment(c,a,"grain",rng.randi_range(1,3),1)
			if i%71==0:s.adjust_priority("grain",rng.randi_range(-1,1))
			if i in [8,63,125,203,320,407]:
				var cut:=a+Vector2i(rng.randi_range(1,7),0)
				if s.road_cells.has(cut):assert(s.split_road(cut))
			if i%79==0:
				var copy=Sim.new()
				assert(copy.load_state(s.state_dict().duplicate(true)))
				for j in range(12):
					s.tick(.1)
					copy.tick(.1)
				assert(copy.stock==s.stock and copy.receipts==s.receipts and copy.flags==s.flags and copy.roads==s.roads)
			s.tick(.1)
			invariant()
		step(2400)
		invariant()
		if s.receipts.size()!=s.next_parcel_id-1:
			print(seed_id," ",s.receipts.size(),"/",s.next_parcel_id-1," stock ",s.buildings[id].stock," carriers ",s.roads.map(func(r):return [r.state,r.dir,r.cargo.size(),r.t])," flags ",s.flags.values().map(func(q):return [q.size(),q.front().path if not q.is_empty() else []]))
		assert(s.receipts.size()==s.next_parcel_id-1)
	print("NETWORK_PASS 12 seeds, carrying, priorities, flag splits, save/load, drain")
	quit()
