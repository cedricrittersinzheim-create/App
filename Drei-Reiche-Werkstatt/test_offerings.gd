extends "res://test_m4.gd"
const Realm=preload("res://realms.gd")
func run():
	for c in ["alpine","highland","river"]:
		s.setup(c,2026,64)
		s.stock.gemstone=1
		s.stock.hide=3
		Realm.command(s,"bless_gem")
		assert(s.stock.gemstone==1)
		var id=build("shrine")
		assert(id>0)
		step(160)
		assert(s.buildings[id].done)
		var grain=s.stock.grain
		Realm.command(s,"bless_hide")
		if c=="alpine":
			assert(s.stock.hide==0)
			Realm.command(s,"bless_gem")
			assert(s.stock.gemstone==1)
			step(121)
		else:assert(s.stock.hide==3)
		Realm.command(s,"bless_gem")
		assert(s.stock.gemstone==0 and s.stock.grain==grain)
		Realm.command(s,"bless")
		assert(s.stock.grain==grain)
	print("OFFERINGS_PASS")
	quit()
