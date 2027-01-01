extends RefCounted

# Simultaneous round exchange with deterministic tactical variance (replay/save-safe).
# Both soldiers in a pair strike in the same round before casualties are removed.
static func _rank_mult(rules:Dictionary,rank:int)->float:
	var step:=float(rules.get("rank_step",0.55))
	return 1.0+step*float(maxi(0,rank-1))

static func _tactical_factor(rules:Dictionary,seed_val:int,round_idx:int,pair_idx:int,salt:int)->float:
	var v:=float(rules.get("variance",0.12))
	if v<=0.0:return 1.0
	var h:int=absi((seed_val*73856093)^(round_idx*19349663)^(pair_idx*83492791)^(salt*2971215073))%1001
	return 1.0+((float(h)/500.0)-1.0)*v

static func exchange(rules:Dictionary,attack:Array,defense:Array,ap:float,dp:float,seed_val:int=0,round_idx:int=0):
	var pairs:int=mini(attack.size(),defense.size())
	var dead_a:Array[int]=[]
	var dead_d:Array[int]=[]
	for i in range(pairs-1,-1,-1):
		var a:Dictionary=attack[i]
		var d:Dictionary=defense[i]
		var a_dmg:int=maxi(1,roundi(float(rules.damage)*ap*_rank_mult(rules,int(a.rank))*_tactical_factor(rules,seed_val,round_idx,i,1)))
		var d_dmg:int=maxi(1,roundi(float(rules.damage)*dp*_rank_mult(rules,int(d.rank))*_tactical_factor(rules,seed_val,round_idx,i,2)))
		a.hp=int(a.get("hp",rules.health))-d_dmg
		d.hp=int(d.get("hp",rules.health))-a_dmg
		if a.hp<=0:dead_a.append(i)
		if d.hp<=0:dead_d.append(i)
	for idx in dead_a:attack.remove_at(idx)
	for idx in dead_d:defense.remove_at(idx)

static func rounds(rules:Dictionary,battle:Dictionary,attack:Array,defense:Array,ap:float,dp:float,dt:float):
	battle.duel=float(battle.get("duel",0.0))+dt
	var seed_val:int=int(battle.get("id",0))
	while battle.duel+.000001>=rules.duel_seconds and not attack.is_empty() and not defense.is_empty():
		battle.duel=maxf(0.,battle.duel-rules.duel_seconds)
		var r_idx:int=int(battle.get("round",0))
		exchange(rules,attack,defense,ap,dp,seed_val,r_idx)
		battle["round"]=r_idx+1

static func losses(rules:Dictionary,attack:Array,defense:Array,ap:float,dp:float,seed_val:int=0)->int:
	var a:=attack.duplicate(true)
	var d:=defense.duplicate(true)
	var r_idx:=0
	while not a.is_empty() and not d.is_empty() and r_idx<64:
		exchange(rules,a,d,ap,dp,seed_val,r_idx)
		r_idx+=1
	return attack.size()-a.size()
