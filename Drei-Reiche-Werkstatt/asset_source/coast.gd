extends SceneTree
func _initialize():call_deferred("run")
func run():
	var s=preload("res://simulation.gd").new()
	s.setup("alpine",707,64)
	var a=preload("res://ai_controller.gd").new()
	a.ai=s
	for p in s.tiles:
		var q:Vector2i=p-s.start
		if abs(q.x)<19 and abs(q.y)<16:
			var t=s.tiles[p]
			t.trees=0
			t.rock=false
			t.ore=""
			t.height=0.
			t.water=q.y<=-4 and q.y>=-11 and absi(q.x)<15 and not (q.y<=-8 and q.x>=6 and q.x<=9)
			if not t.water and (q.y>5 or abs(q.x)>8):
				t.height=.45+.43*sin(q.x*.68)*cos(q.y*.31)
				if posmod(q.x*61+q.y*37,9)<3:t.trees=3
	for k in ["boards","stone","iron","grain"]:s.stock[k]=94 if k=="boards" else 55
	for k in ["house","storage","port","shipyard","shrine","port","fish","farm"]:
		assert(a.try_build(k),k)
		for j in 1450:s.tick(.1)
		assert(s.buildings.values().back().done)
	var rules=preload("res://realms.gd")
	for i in 2:
		print(rules.command(s,"ship"))
		for j in 2100:s.tick(.1)
	assert(rules.state(s).ships==2)
	assert(s.stock.boards>=15)
	rules.state(s).message="F2 öffnet den Reichsrat. Wähle Seefahrt für die erste Expedition."
	var pos=preload("res://hex_grid.gd").world(s.start+Vector2i(1,-2))
	assert(s.save_game("res://coast.save",{"zoom":15.,"hour":15.5,"camera_focus":Vector3(pos.x,0,pos.y)}))
	print("COAST_START_PASS")
	quit()
