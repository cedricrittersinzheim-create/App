extends RefCounted
# Synchronize a lunge, guard and recoil with the simulation's duel timer.
static func apply(actor,seconds:float,defending:bool):
	actor.working=true
	actor.apply_costume(false,false)
	if actor.player and actor.player.has_animation("Arbeit"):
		var clip=actor.player.get_animation("Arbeit")
		actor.player.seek(clampf(seconds/1.1,0.,1.)*clip.length,true)
	var cycle:=fposmod(seconds+(0.53 if defending else 0.),1.06)/1.06
	var lift:=smoothstep(.0,.28,cycle)-smoothstep(.28,.44,cycle)
	var block:=smoothstep(.45,.66,cycle)-smoothstep(.85,1.,cycle)
	var hit:=smoothstep(.24,.4,cycle)-smoothstep(.41,.6,cycle)
	if actor.costume:actor.costume.rotation.z=.12*block-.045*hit
	actor.arms[1].rotation.x=-.72-1.68*lift-.66*hit
	actor.forearms[1].rotation.x=-.32-.4*lift
	actor.arms[0].rotation.x=-.74-.55*block
	actor.torso.rotation.x=.22*hit-.14*block
	actor.torso.rotation.y=.48*(lift-hit)
	actor.torso.rotation.z=.13*block-.07*hit
	actor.legs[0].rotation.x=.29*hit
	actor.legs[1].rotation.x=-.29*hit
	actor.hips.position.y=.23-.03*block
