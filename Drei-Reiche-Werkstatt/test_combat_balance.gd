extends SceneTree
const Combat=preload("res://combat.gd")
const Sim=preload("res://simulation.gd")
const AI=preload("res://ai_controller.gd")
func _initialize():
	var s=Sim.new()
	s.setup("alpine",2026,64)
	var rules=s.military
	for n in [1,3,4]:
		var wins:=0
		var total:=0
		for a in rules.culture_power.values():
			for d in rules.culture_power.values():
				for ra in [1,2,3]:
					for rd in [1,2,3]:
						for wall in [1.,rules.palisade_power]:
							var attackers=[{"rank":ra}]
							var guards=[]
							for i in n:guards.append({"rank":rd})
							var duel={"id":7,"duel":0.,"round":0}
							var predicted=Combat.losses(rules,attackers,guards,a,d*wall,7)
							while attackers and guards:Combat.rounds(rules,duel,attackers,guards,a,d*wall,.1)
							assert(predicted==int(attackers.is_empty()))
							if guards.is_empty():wins+=1
							total+=1
		print("BALANCE_PASS 1 vs ",n," attacker wins ",wins,"/",total)
	# Simultaneous exchange check: equal 1v1 with 0 variance should both die on the same round
	var no_var:Dictionary=rules.duplicate(true)
	no_var.variance=0.0
	var a1=[{"rank":1}]
	var d1=[{"rank":1}]
	var clk={"id":1,"duel":0.,"round":0}
	Combat.rounds(no_var,clk,a1,d1,1.,1.,4.4)
	assert(a1.is_empty() and d1.is_empty(),"Simultaneous equal 1v1 should trade evenly")
	# Highland +10% bonus works at Rank 2 too!
	var ha=[{"rank":2}]
	var ad=[{"rank":2}]
	var clk2={"id":2,"duel":0.,"round":0}
	Combat.rounds(no_var,clk2,ha,ad,1.1,1.0,4.4)
	assert(not ha.is_empty() and ad.is_empty(),"Highland Rank 2 bonus must win vs 1.0")
	# Save/load determinism check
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
	c.battles=[{"side":2,"id":1,"target":2,"state":"duel","duel":0.,"round":0,"units":[c.ai.new_soldier()]}]
	c.advance_battles(1.1)
	assert(s.save_game("user://damage.save",{"opponent":c.state()}))
	var copy=Sim.new()
	assert(copy.load_game("user://damage.save"))
	var other=AI.new()
	assert(other.restore(copy,copy.saved_extras.opponent))
	c.advance_battles(3.3)
	other.advance_battles(3.3)
	assert(copy.buildings==s.buildings and other.ai.enemy_posts==c.ai.enemy_posts)
	print("CAPTURE_PASS simultaneous combat, Highland Rank 2, seeded variance, save determinism")
	quit()
