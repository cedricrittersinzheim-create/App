extends RefCounted
const Hex=preload("res://hex_grid.gd")
var edits:Dictionary={}
var undo:Array=[]
var map_key:=""
var origin:=Vector2i(-1,-1)
func select(s):
	choose(s.culture,s.size,s.seed_value)
func choose(c,n,seed_value):
	var key:="%s-%d-%d"%[c,n,seed_value]
	if key==map_key:return
	map_key=key
	origin=Vector2i(-1,-1)
	edits.clear()
	undo.clear()
	var path:="user://landschaft-"+key+".json"
	if FileAccess.file_exists(path):
		var raw=JSON.parse_string(FileAccess.get_file_as_string(path))
		if raw is Array:
			for row in raw:
				if row is Array and row.size()==3 and row[0] is float and row[1] is float and row[2] in ["Wald","Wiese","Fels","HQ"]:
					if row[2]=="HQ":
						var pos:=Vector2i(row[0],row[1])
						if Rect2i(8,8,n-16,n-16).has_point(pos):origin=pos
						continue
					edits[Vector2i(row[0],row[1])]=row[2]
func store()->bool:
	var rows:Array=[]
	if origin.x>=0:rows.append([origin.x,origin.y,"HQ"])
	for p in edits:rows.append([p.x,p.y,edits[p]])
	var path:="user://landschaft-"+map_key+".json"
	var f:=FileAccess.open(path+".tmp",FileAccess.WRITE)
	if not f:return false
	f.store_string(JSON.stringify(rows))
	f.close()
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(path+".tmp"),ProjectSettings.globalize_path(path))==OK
func allowed(s,p):
	return s.tiles.has(p) and Hex.distance(s.start,p)>4 and not s.tiles[p].water and s.tiles[p].ore=="" and not s.flags.has(p) and not s.occupied.has(p)
func paint(s,center,kind,radius:=1):
	if kind not in ["Wald","Wiese","Fels"]:return
	var delta:Dictionary={}
	for p in Hex.range_cells(center,clampi(radius,0,2)):
		if not allowed(s,p):continue
		delta[p]=edits.get(p,"")
		edits[p]=kind
	if not delta.is_empty():undo.append(delta)
func revert():
	if undo.is_empty():return
	var delta:Dictionary=undo.pop_back()
	for p in delta:
		if delta[p]=="":edits.erase(p)
		else:edits[p]=delta[p]
func apply(s):
	select(s)
	for p in edits:
		if not allowed(s,p):continue
		s.tiles[p].trees=4 if edits[p]=="Wald" else 0
		s.tiles[p].rock=edits[p]=="Fels"
		if s.tiles[p].rock:s.stone_reserves[p]=int(s.construction.quarry.capacity)
		else:s.stone_reserves.erase(p)
		s.touch_resource(p)
