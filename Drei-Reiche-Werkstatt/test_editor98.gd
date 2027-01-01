extends SceneTree
func _initialize():call_deferred("run")
func run():
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.set_process(false)
	var m=g.menu_m7
	m.select_mode("solo")
	m.seed_choice.value=675432
	var c=m.CULTURES[m.culture_choice.selected]
	var n=m.SIZES[m.size_choice.selected]
	var brush=m.landscape_brush
	brush.choose(c,n,int(m.seed_choice.value))
	var path="user://landschaft-"+brush.map_key+".json"
	assert(not FileAccess.file_exists(path))
	brush.origin=Vector2i(12,13)
	var s=load("res://simulation.gd").new()
	s.setup(c,int(m.seed_choice.value),n,brush.origin)
	var found=false
	for p in s.tiles:
		if not brush.allowed(s,p):continue
		brush.paint(s,p,"Wald",2)
		if brush.edits.size()==19:
			brush.revert()
			assert(brush.edits.is_empty())
			brush.paint(s,p,"Wald",1)
			assert(brush.edits.size()==7)
			brush.paint(s,p,"Fels",0)
			brush.apply(s)
			assert(s.stone_reserves.has(p))
			brush.paint(s,p,"Wiese",0)
			brush.apply(s)
			assert(not s.stone_reserves.has(p) and not s.tiles[p].rock)
			found=true
			break
		brush.revert()
	assert(found)
	brush.paint(s,s.start,"Fels",2)
	assert(not brush.edits.has(s.start))
	assert(brush.store())
	brush.map_key=""
	m.preview_map()
	assert(brush.origin==Vector2i(12,13) and brush.edits.size()==7)
	m.season.select(2)
	m.start_mode("solo")
	s=g.sim
	assert(s.get_meta("cycle") and s.start==brush.origin and s.buildings[1].p==s.start and s.flags.has(s.hq_flag))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("M78_M89_PASS")
	m.ledger.show()
	s.flags[s.hq_flag].append({"res":"boards"})
	s.receipts[10001]={"res":"boards"}
	s.transport_priorities.boards=4
	m.refresh_ledger()
	var row=m.stock_rows.boards
	assert([row[0].text,row[1].text,row[2].text,row[3].text]==[str(s.stock.boards),"1","1","4"])
	s.flags[s.hq_flag].clear()
	s.receipts.clear()
	var r=g.council.R.state(s)
	r.message="Lieferung"
	g.council._process(1.)
	assert(g.status.text=="Lieferung" and r.message=="")
	print("M80_PASS")
	quit()
