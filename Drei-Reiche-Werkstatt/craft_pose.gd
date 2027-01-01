extends RefCounted
# Stroke, cycles per second, reach, torso inclination, twist.
const PROFILES={
	"armory":["strike",1.24,1.52,.23,.21],"smith":["strike",1.08,1.83,.29,.25],
	"mint":["strike",1.6,1.16,.19,.09],"brickworks":["strike",.76,.92,.44,.08],
	"bakery":["knead",.85,.56,.4,.09],"cheese":["knead",.44,.48,.28,.14],
	"clay":["scoop",.52,1.07,.59,.42],"coal":["strike",.83,1.58,.51,.28],
	"gold":["strike",.98,1.31,.38,.24],"graniteMine":["strike",.68,1.9,.55,.31],
	"gemMine":["strike",1.37,.82,.22,.11],"saltMine":["strike",1.12,1.23,.33,.32],
	"iron":["strike",.87,1.66,.47,.29],"geo":["strike",.72,1.02,.37,.22],
	"farm":["sweep",.66,.69,.36,.78],"tannery":["sweep",.78,.5,.32,.49],
	"butcher":["strike",1.11,1.11,.22,.18],"curing":["sweep",.5,.4,.18,.38],
	"sawmill":["saw",1.03,1.19,.25,.23],"weaver":["saw",1.46,.75,.13,.26],
	"bowmaker":["draw",.55,.88,.15,.25],"crossbow":["draw",.67,.75,.21,.23],
	"hunter":["draw",.32,1.28,.13,.42],"barracks":["draw",.91,1.43,.2,.62],
	"well":["haul",.53,1.45,.31,.06],"irrigation":["haul",.61,1.24,.39,.27],
	"fish":["cast",.27,1.94,.27,.25],"mill":["turn",.8,.91,.27,.39],
	"brewery":["turn",.48,.78,.17,.55],"distillery":["turn",.42,.66,.23,.41],
	"smelter":["scoop",.49,1.23,.41,.53],"pig":["scoop",.46,.99,.33,.35],
	"oxstable":["sweep",.54,1.07,.26,.45],"sheep":["sweep",1.41,.4,.36,.21],
	"shepherd":["haul",.42,.72,.24,.31],"dairy":["haul",1.2,.53,.42,.18]
}
static func pose(w,role:String,seconds:float):
	if not PROFILES.has(role):return
	var spec:Array=PROFILES[role]
	var t:float=TAU*seconds*spec[1]
	# Preparation, stroke and recovery have different speeds.
	t+=.32*sin(t+float(spec[4]))-.12*sin(2.*t)
	var a:=.5+.5*sin(t)
	var b:=.5+.5*cos(t)
	var reach:float=spec[2]
	var left:=.28
	var right:=a
	match spec[0]:
		"strike":right=pow(a,2.4);left=.16+.18*b
		"knead":right=.2+a;left=right
		"sweep":left=b*.65;right=.5+.3*b
		"saw":left=1.-a
		"haul":left=1.-a;w.forearms[0].rotation.x=-.8*a
		"draw":left=.85;right=.45+.45*a;w.forearms[1].rotation.x=-1.24*a
		"cast":right=.25+.92*pow(a,4.);left=.35+.33*a
		"turn":left=.55+.3*b;right=.65+.35*a;w.forearms[1].rotation.x=-.75*b
		"scoop":right=.25+.7*a;left=.3+.45*a
	if w.costume and w.player and w.player.has_animation("Arbeit"):
		var clip=w.player.get_animation("Arbeit")
		w.player.seek(fposmod(t,TAU)/TAU*clip.length,true)
		w.costume.rotation.z=.12*float(spec[4])*cos(t)
	w.arms[1].rotation.x=-.35-reach*right
	w.arms[0].rotation.x=-.35-reach*left
	w.torso.rotation.x=.06+float(spec[3])*(1.-a)
	w.torso.rotation.y=float(spec[4])*cos(t)
	w.hips.position.y=.23-.03*(1.-a)
