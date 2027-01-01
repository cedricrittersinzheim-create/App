extends SceneTree
const Combat=preload("res://combat.gd")
const Sim=preload("res://simulation.gd")
const AI=preload("res://ai_controller.gd")
func _initialize():
	var s=Sim.new()
	s.setup("alpine",2026,64)
	var rules=s.military
	var results:={}
	for n in [1,3,4]:
		var wins:=0
		var total:=0
		for a in rules.culture_power.values():
			for d in rules.culture_power.values():
				for ra in [1,2]:
					for rd in [1,2]:
						for wall in [1.,rules.palisade_power]:
							for interval in [.05,.1,.2,.4,.7,1.,1.1,1.3,1.8,2.4,4.,10.,60.]:
								var attackers=[{"rank":ra}]
								var guards=[]
								for i in n:guards.append({"rank":rd})
								var duel={"duel":0.}
								var predicted=Combat.losses(rules,attackers,guards,a,d*wall)
								while attackers and guards:Combat.rounds(rules,duel,attackers,guards,a,d*wall,interval)
								assert(predicted==int(attackers.is_empty()))
								if guards.is_empty():wins+=1
								if n>1:assert(not guards.is_empty())
								total+=1
		results[n]=[wins,total]
		print("BALANCE_PASS 1 vs ",n," attacker wins ",wins,"/",total)
	var attackers=[{"rank":1}]
	var guards=[{"rank":1}]
	var clock={"duel":0.}
	for i in 10:Combat.rounds(rules,clock,attackers,guards,1.,1.,.1)
	assert(not attackers[0].has("hp"))
	Combat.rounds(rules,clock,attackers,guards,1.,1.,.1)
	assert(attackers[0].hp==68 and guards[0].hp==68)
	Combat.rounds(rules,clock,attackers,guards,1.,1.,3.3)
	assert(attackers.is_empty() and guards[0].hp==4)
	var c=AI.new()
	c.setup(s,"easy")
	var tower=s.start+Vector2i(10,0)
	var lost=s.start+Vector2i(11,0)
	var safe=s.start+Vector2i(9,0)
	for p in [tower,lost,safe]:
		var id=s.next_id
		s.next_id+=1
		var flag=p+Vector2i(0,1)
		s.buildings[id]={"id":id,"p":p,"rot":0,"type":"tower" if id==2 else "well","flag":flag,"stock":{},"pending":{},"occupied":true,"garrison":[s.new_soldier()],"done":true}
		s.flags[flag]=[]
		s.occupied[p]=id
	c.battles=[{"side":2,"id":1,"target":2,"state":"duel","duel":0.,"units":[c.ai.new_soldier()]}]
	c.advance_battles(1.1)
	assert(s.buildings[2].garrison[0].hp==65 and c.battles[0].units[0].hp==68)
	assert(s.save_game("user://damage.save",{"opponent":c.state()}))
	var copy=Sim.new()
	assert(copy.load_game("user://damage.save"))
	var other=AI.new()
	assert(other.restore(copy,copy.saved_extras.opponent))
	c.advance_battles(2.2)
	other.advance_battles(2.2)
	assert(copy.buildings==s.buildings and other.ai.enemy_posts==c.ai.enemy_posts)
	assert(s.buildings[2].captured and s.buildings[3].fire==120 and s.buildings.has(4))
	assert(s.owned(safe) and c.ai.territory(safe)==2 and c.ai.enemy_posts[tower].garrison[0].hp==4)
	assert(s.under_hq(tower) and c.ai.owned(tower) and s.territory(tower)==2)
	assert(s.owned(s.start) and not c.ai.owned(s.start))
	print("CAPTURE_PASS damage, timing, saved HP, radius, HQ immunity")
	quit()
