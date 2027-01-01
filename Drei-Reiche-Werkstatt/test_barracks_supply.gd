extends "res://test_m5.gd"
func run():
	for c in ["alpine","highland","river"]:
		s.setup(c,2026,64)
		var id=build("barracks")
		assert(id>0)
		var b=s.buildings[id]
		var recipe=s.catalogue.barracks.input
		for res in recipe:s.stock[res]=15
		s.stock.shield=0
		for i in 5500:
			s.tick(.1)
			for res in recipe:
				assert(b.stock.get(res,0)+b.requested.get(res,0)<=12)
		assert(b.done)
		for res in recipe:
			if res!="shield":assert(b.stock[res]==12)
		s.stock.shield=1
		for i in 1000:
			s.tick(.1)
			if s.production_ledger.has(id):break
		assert(s.production_ledger[id].output.soldier==1)
		for res in recipe:
			assert(s.production_ledger[id].input[res]==1)
			assert(b.stock[res]==(0 if res=="shield" else 11))
		print("BARRACKS_PASS ",c," 12 stored per input, one consumed per soldier")
	quit()
