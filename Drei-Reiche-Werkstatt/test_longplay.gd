extends "res://test_m6_conflict.gd"
const Realm=preload("res://realms.gd")
func run():
	var war=OS.get_environment("DR_BATTLE")=="1"
	var launched=false
	var player=Sim.new()
	player.setup("river",2026,64)
	var c=AI.new()
	c.setup(player,"normal")
	var helper=AI.new()
	helper.ai=player
	helper.human=c.ai
	helper.config=c.config
	helper.settings=c.settings
	var now=Time.get_ticks_msec()
	for i in int(player.military.deadline_ticks):
		player.tick(.1)
		c.tick(.1)
		if i%90==89:
			helper.balance_production()
			if war and not launched and helper.count_type("tower")==0 and player.buildings.size()>=8 and helper.construction_sites()<2:
				assert(build_near(player,helper,"tower",player.start+Vector2i(-7,-3))>0)
			else:helper.plan()
		if war and not launched and i>=15000 and i%100==0:
			for source in player.buildings.values():
				if source.type!="fortress" or source.get("garrison",[]).size()<6:continue
				for target in c.ai.buildings.values():
					if target.type not in ["tower","fortress"]:continue
					var reason=c.launch(1,source.id,target.id)
					if reason!="":
						if i%3000==0:print("WAIT ",reason)
						continue
					launched=true
					assert(player.save_game("user://long.save",{"opponent":c.state()}))
					var restored=Sim.new()
					assert(restored.load_game("user://long.save"))
					var controller=AI.new()
					assert(controller.restore(restored,restored.saved_extras.opponent))
					assert(controller.battles==c.battles and restored.buildings==player.buildings)
					player=restored
					c=controller
					helper.ai=player
					helper.human=c.ai
					print("RELOAD_PASS ",i," units ",c.battles[0].units.size())
					break
		if i%3000==2999:
			for s in [player,c.ai]:
				var sites=[]
				var guards=0
				for b in s.buildings.values():
					if not b.done:sites.append([b.type,b.stock,b.requested])
					guards+=b.get("garrison",[]).size()
				for n in s.stock.values():assert(n>=0)
				print(i+1," ",s.culture," buildings ",s.buildings.size()," guards ",guards," receipts ",s.receipts.size()," sites ",sites," ms ",Time.get_ticks_msec()-now)
		if Realm.state(player).result!="":break
	for s in [player,c.ai]:
		print(s.culture," stock ",s.stock)
		for b in s.buildings.values():print(b.type," ",s.production_ledger.get(b.id,{}).get("output",{})," ",b.stock," ",b.get("paused",false))
	print(c.events.filter(func(event):return event.type in ["capture","repelled","reclaim"]))
	if war:
		assert(launched and c.events.any(func(event):return event.type in ["capture","repelled"]))
	else:
		assert(c.ai.buildings.values().any(func(b):return b.type=="fortress" and b.occupied))
		for site in c.ai.buildings.values():
			if site.type=="quarry":assert(c.ai.production_ledger[site.id].output.stone>2)
			if site.type=="barracks":assert(site.stationed.size()<=8)
	assert(Realm.state(player).result!="")
	var score=Realm.state(player).final_points
	assert(score==[Realm.state(c.ai).final_points[1],Realm.state(c.ai).final_points[0]])
	print("LONGPLAY_PASS ",player.simulation_ticks," ",Realm.state(player).result," ",score)
	quit()
