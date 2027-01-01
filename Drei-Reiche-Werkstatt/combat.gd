extends RefCounted

# A round is one exchange. A fallen soldier cannot strike again.
static func exchange(rules:Dictionary,attack:Array,defense:Array,ap:float,dp:float):
	# Resolve disjoint pairs from the back so removals never shift a pending pair.
	for i in range(mini(attack.size(),defense.size())-1,-1,-1):
		var a:Dictionary=attack[i]
		var d:Dictionary=defense[i]
		a.hp=int(a.get("hp",rules.health))-roundi(float(rules.damage)*dp*int(d.rank))
		if a.hp<=0:
			attack.remove_at(i)
			continue
		d.hp=int(d.get("hp",rules.health))-roundi(float(rules.damage)*ap*int(a.rank))
		if d.hp<=0:defense.remove_at(i)

static func rounds(rules:Dictionary,battle:Dictionary,attack:Array,defense:Array,ap:float,dp:float,dt:float):
	battle.duel+=dt
	while battle.duel+.000001>=rules.duel_seconds and not attack.is_empty() and not defense.is_empty():
		battle.duel=maxf(0.,battle.duel-rules.duel_seconds)
		exchange(rules,attack,defense,ap,dp)

static func losses(rules:Dictionary,attack:Array,defense:Array,ap:float,dp:float)->int:
	var a:=attack.duplicate(true)
	var d:=defense.duplicate(true)
	while not a.is_empty() and not d.is_empty():exchange(rules,a,d,ap,dp)
	return attack.size()-a.size()
