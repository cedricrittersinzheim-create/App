extends RefCounted
const Hex=preload("res://hex_grid.gd")
var max_height:=0.
var normals_cache:Dictionary={}
# Simulation grid is unchanged; this is a purely visual surface with shared vertices and continuous height.
const LAND := Color("#80974e")
const ROCK := Color("#9c917e")
const WATER_GROUND := Color("#6a8e7c")
# Vertex alpha stores exploration independently of the ground colour.

var sim
var corners:Dictionary={}
var center_colors:Dictionary={}
var corner_colors:Dictionary={}
var bases:Dictionary={}
const CHUNK_SIZE:=16
var chunks:Dictionary={}
var snapshots:Dictionary={}
var rebuilt_chunks:=0

func ground_vertex_count(parent:Node3D)->int:
	var count:=0
	for child in parent.get_node("SeamlessTerrain").get_children():
		count+=child.mesh.get_faces().size()
	return count

func build_ground(parent:Node3D,ground:Material):
	var container:=Node3D.new()
	container.name="SeamlessTerrain"
	parent.add_child(container)
	var groups:Dictionary={}
	var dirty:Dictionary={}
	var current:Dictionary={}
	# Three cells cover smoothed bases, shared corners and sampled normals.
	for p:Vector2i in sim.tiles:
		var key:=p/CHUNK_SIZE
		if not groups.has(key):groups[key]=[]
		groups[key].append(p)
		var t:Dictionary=sim.tiles[p]
		var state:Array=[t.height,t.water,center_colors[p]]
		current[p]=state
		if chunks.has(key) and snapshots.get(p)!=state:
			var lo:Vector2i=(p-Vector2i(3,3))/CHUNK_SIZE
			var hi:Vector2i=(p+Vector2i(3,3))/CHUNK_SIZE
			for x in range(lo.x,hi.x+1):
				for y in range(lo.y,hi.y+1):dirty[Vector2i(x,y)]=true
	snapshots=current
	rebuilt_chunks=0
	var next:Dictionary={}
	for key in groups:
		var node:=MeshInstance3D.new()
		node.name="Ground_%d_%d"%[key.x,key.y]
		node.material_override=ground
		if dirty.has(key) or not chunks.has(key):
			rebuilt_chunks+=1
			node.mesh=make_chunk(groups[key])
		else:node.mesh=chunks[key]
		next[key]=node.mesh
		container.add_child(node)
	chunks=next

func make_chunk(cells:Array)->ArrayMesh:
	var v:=PackedVector3Array()
	var n:=PackedVector3Array()
	var col:=PackedColorArray()
	var uv:=PackedVector2Array()
	for p in cells:
		var center:=Hex.world(p)
		var h:=Vector3(center.x,base(p),center.y)
		for i in range(6):
			var aa:=Hex.corner_world(p,i)
			var bb:=Hex.corner_world(p,i+1)
			var a:=Vector3(aa.x,corner(p,i),aa.y)
			var b:=Vector3(bb.x,corner(p,i+1),bb.y)
			triangle(v,n,col,uv,a,b,h,corner_color(p,i),corner_color(p,i+1),center_colors[p])
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=v
	arrays[Mesh.ARRAY_NORMAL]=n
	arrays[Mesh.ARRAY_COLOR]=col
	arrays[Mesh.ARRAY_TEX_UV]=uv
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh

var tree_data:Array=[]
var water_data:Array=[]
var detail_data:Array=[]
var weather_mats:Array[ShaderMaterial]=[]
var reed_data:Array=[]
var fern_data:Array=[]
var grass_data:Array=[]
var shrubs_data:Array=[]
var flowers_data:Array=[]
var nature_meshes:Dictionary={}
var nature_batches:Array=[]
var revealed_cells:Array=[]
var base_weather_mats:Array[ShaderMaterial]=[]
var density:int=1
const NatureMesh=preload("res://nature_mesh.gd")
var mesh_builder=NatureMesh.new()
var noise:=FastNoiseLite.new()

func setup(s):
	if sim!=s or snapshots.size()!=s.tiles.size():
		chunks.clear()
		snapshots.clear()
	sim=s
	noise.seed=s.seed_value+334
	noise.frequency=.12
	corners.clear()
	normals_cache.clear()
	max_height=0.
	bases.clear()
	center_colors.clear()
	corner_colors.clear()
	revealed_cells.clear()
	for p in sim.tiles:
		var t:Dictionary=sim.tiles[p]
		if t.seen:revealed_cells.append(p)
		max_height=maxf(max_height,float(t.height)*1.24+.17)
		var col:=LAND.lerp(Color("#b2ad79"),clampf(float(t.height)*.32,0,1))
		col=col.lightened(noise.get_noise_2d(p.x,p.y)*.17)
		if t.trees>0:col=col.lerp(Color("#526942"),.32)
		var meadow:=noise.get_noise_2d(p.x*3.1,p.y*3.1)
		col=col.lerp(Color("#b0a865"),clampf(meadow*.13,0,.13))
		if t.rock:col=col.lerp(ROCK,.53+.14*noise.get_noise_2d(p.x,p.y))
		if t.water:col=WATER_GROUND
		else:
			var shoreline:=0
			for d in Hex.DIRS:
				if s.tiles.has(p+d) and s.tiles[p+d].water:shoreline+=1
			if shoreline>0:col=col.lerp(Color("#b2a57a"),minf(.50,shoreline*.16))
		if not t.seen:
			# Show only land and water relief, without resource tint.
			col=Color("#485860") if t.water else Color("#646360").lerp(Color("#787672"),clampf(float(t.height)*.48,0,1))
			col.a=0.
		elif not sim.owned(p):col=col.darkened(.09)
		center_colors[p]=col

func base(p:Vector2i)->float:
	if not sim.tiles.has(p):return 0.
	var tile:Dictionary=sim.tiles[p]
	if bases.has(p):return bases[p]
	if tile.water:return -.31
	# Preserve the simulation's height for rules; ease the visible banks and hill crests.
	var nearby:=0.
	var count:=0
	var water_near:=0
	for d in Hex.DIRS:
		var q:Vector2i=p+d
		if sim.tiles.has(q):
			count+=1
			var nt:Dictionary=sim.tiles[q]
			nearby+=float(nt.height)
			if nt.water:water_near+=1
	var height:=lerpf(float(tile.height),nearby/maxi(1,count),.34)
	# Only presentation changes. The path picker, roads and models sample this same surface.
	var relief:=smoothstep(.18,1.15,height)
	var fold:=noise.get_noise_2d(p.x*.59+9.,p.y*.59-11.)
	height+=height*.22*relief+fold*(.105+.14*relief)
	if water_near>0:height=lerpf(height,.10,minf(.65,.26*water_near))
	bases[p]=height+.055
	return bases[p]

# Corners shared by exactly three axial cells, keyed on an integer vertex lattice.
func corner(p:Vector2i,i:int)->float:
	var key:=Hex.corner_key(p,i)
	if corners.has(key):return corners[key]
	var h:=0.
	var n:=0
	var wet:=0
	for q in [p,p+Hex.DIRS[posmod(i,6)],p+Hex.DIRS[posmod(i+1,6)]]:
		if sim.tiles.has(q):
			h+=base(q);n+=1
			if sim.tiles[q].water:wet+=1
	var value=h/maxi(n,1)
	if wet>=2:value=minf(value,-.08)
	corners[key]=value
	return value

func corner_color(p:Vector2i,i:int)->Color:
	var key:=Hex.corner_key(p,i)
	if corner_colors.has(key):return corner_colors[key]
	var col:=Color(0,0,0,0)
	var n:=0
	for q in [p,p+Hex.DIRS[posmod(i,6)],p+Hex.DIRS[posmod(i+1,6)]]:
		if center_colors.has(q):
			col+=center_colors[q];n+=1
	col=col/maxi(n,1)
	corner_colors[key]=col
	return col

# Exact barycentric height of one of the six rendered triangles.
func sample(x:float,z:float)->float:
	var w:=Vector2(x,z)
	var p:=Hex.cell(w)
	if not sim.tiles.has(p):return 0.
	var center:=Hex.world(p)
	var d:=w-center
	var h:=base(p)
	if d.length_squared()<.000000001:return h
	var i:=posmod(floori(fposmod(atan2(d.y,d.x)-PI/6.,TAU)/(PI/3.)),6)
	var a:=Hex.corner_world(p,i)-center
	var b:=Hex.corner_world(p,i+1)-center
	var area:=a.cross(b)
	var u:=d.cross(b)/area
	var v:=a.cross(d)/area
	return h*(1.-u-v)+corner(p,i)*u+corner(p,i+1)*v

func normal(x:float,z:float)->Vector3:
	var d:=.24
	var key:=Vector2(x,z).snapped(Vector2(.0001,.0001))
	if normals_cache.has(key):return normals_cache[key]
	var gx:=(sample(x-d,z)-sample(x+d,z))*2.+(sample(x-d,z-d)-sample(x+d,z-d))+(sample(x-d,z+d)-sample(x+d,z+d))
	var gz:=(sample(x,z-d)-sample(x,z+d))*2.+(sample(x-d,z-d)-sample(x-d,z+d))+(sample(x+d,z-d)-sample(x+d,z+d))
	var value:=Vector3(gx,8.*d,gz).normalized()
	normals_cache[key]=value
	return value

func cell_triangles(p:Vector2i)->Array:
	var center:=Hex.world(p)
	var h:=Vector3(center.x,base(p),center.y)
	var result:Array=[]
	for i in range(6):
		var a:=Hex.corner_world(p,i)
		var b:=Hex.corner_world(p,i+1)
		result.append([Vector3(a.x,corner(p,i),a.y),Vector3(b.x,corner(p,i+1),b.y),h])
	return result

func intersect_triangle(origin:Vector3,direction:Vector3,a:Vector3,b:Vector3,c:Vector3)->float:
	var e1:=b-a
	var e2:=c-a
	var cross:=direction.cross(e2)
	var det:=e1.dot(cross)
	if absf(det)<.000001:return INF
	var inv:=1./det
	var delta:=origin-a
	var u:=delta.dot(cross)*inv
	if u<-.0002 or u>1.0002:return INF
	var q:=delta.cross(e1)
	var v:=direction.dot(q)*inv
	if v<-.0002 or u+v>1.0002:return INF
	var t:=e2.dot(q)*inv
	return t if t>=0. else INF

func ray_pick(origin:Vector3,direction:Vector3)->Vector2i:
	if direction.y>=-.00001:return Vector2i(-999,-999)
	var candidates:Dictionary={}
	var top:float=max_height+.5
	var steps:=ceili((top+.7)/.24)
	for i in range(steps+1):
		var height:=top-(top+.7)*float(i)/maxi(1,steps)
		var t:float=(height-origin.y)/direction.y
		if t<0:continue
		var point:=origin+direction*t
		var p:=Hex.cell(Vector2(point.x,point.z))
		for q in Hex.range_cells(p,1):
			if sim.tiles.has(q):candidates[q]=true
	var best:=INF
	var found:=Vector2i(-999,-999)
	for p in candidates:
		for tri in cell_triangles(p):
			var hit:=intersect_triangle(origin,direction,tri[0],tri[1],tri[2])
			if hit<best:
				best=hit;found=p
	var water_t:float=(-.025-origin.y)/direction.y
	if water_t>=0 and water_t<best:
		var w:=origin+direction*water_t
		var cell:=Hex.cell(Vector2(w.x,w.z))
		if sim.tiles.has(cell) and sim.tiles[cell].water and sim.tiles[cell].seen:found=cell
	return found

func triangle(vertices:PackedVector3Array,normals:PackedVector3Array,colors:PackedColorArray,uv:PackedVector2Array,a:Vector3,b:Vector3,c:Vector3,ca:Color,cb:Color,cc:Color):
	for item in [[a,ca],[b,cb],[c,cc]]:
		var v:Vector3=item[0]
		vertices.append(v)
		normals.append(normal(v.x,v.z))
		colors.append(item[1])
		uv.append(Vector2(v.x,v.z)*.35)

func build(parent:Node3D):
	tree_data.clear()
	weather_mats.clear()
	grass_data.clear();reed_data.clear();fern_data.clear()
	shrubs_data.clear()
	flowers_data.clear()
	nature_batches.clear()
	water_data.clear()
	detail_data.clear()
	var wv:=PackedVector3Array()
	var wn:=PackedVector3Array()
	var wc:=PackedColorArray()
	var wu:=PackedVector2Array()
	var rng:=RandomNumberGenerator.new()
	rng.seed=sim.seed_value+110
	for p in sim.tiles:
		var t:Dictionary=sim.tiles[p]
		var center:=Hex.world(p)
		if t.water and t.seen:
			for i in range(6):
				var aa:=Hex.corner_world(p,i)
				var bb:=Hex.corner_world(p,i+1)
				var water_y:=-.025
				var wcol:=Color("#368c99").lerp(Color("#78b5ad"),.18+.15*noise.get_noise_2d(p.x*3,p.y*3))
				for w in [Vector3(aa.x,water_y,aa.y),Vector3(bb.x,water_y,bb.y),Vector3(center.x,water_y,center.y)]:
					wv.append(w);wn.append(Vector3.UP);var depth:float=clampf((water_y-sample(w.x,w.z))/.33,0.,1.)
					wc.append(Color(wcol.r,wcol.g,wcol.b,depth));wu.append(Vector2(w.x,w.z)*.5)
				water_data.append([aa.x,aa.y,bb.x,bb.y,center.x,center.y,water_y,wcol.to_html(false)])
		if t.seen:collect_decor(p,t,center,rng)
	var ground:=ShaderMaterial.new()
	ground.shader=preload("res://ground.gdshader")
	ground.set_shader_parameter("winter",sim.get_meta("winter",false) if sim is Object else false)
	ground.set_shader_parameter("grass_diff",preload("res://assets_m8/world/world_grass_diff.jpg"))
	ground.set_shader_parameter("grass_nor",preload("res://assets_m8/world/world_grass_nor.jpg"))
	ground.set_shader_parameter("grass_rough",preload("res://assets_m8/world/world_grass_rough.jpg"))
	ground.set_shader_parameter("dirt_diff",preload("res://assets_m8/world/world_dirt_diff.jpg"))
	ground.set_shader_parameter("dirt_nor",preload("res://assets_m8/world/world_dirt_nor.jpg"))
	ground.set_shader_parameter("dirt_rough",preload("res://assets_m8/world/world_dirt_rough.jpg"))
	ground.set_shader_parameter("rock_diff",preload("res://assets_m8/world/world_rock_diff.jpg"))
	ground.set_shader_parameter("rock_nor",preload("res://assets_m8/world/world_rock_nor.jpg"))
	ground.set_shader_parameter("rock_rough",preload("res://assets_m8/world/world_rock_rough.jpg"))
	ground.set_shader_parameter("sand_diff",preload("res://assets_m8/world/world_sand_diff.jpg"))
	ground.set_shader_parameter("sand_nor",preload("res://assets_m8/world/world_sand_nor.jpg"))
	ground.set_shader_parameter("sand_rough",preload("res://assets_m8/world/world_sand_rough.jpg"))
	ground.set_shader_parameter("snow_diff",preload("res://assets_m8/world/world_snow_diff.jpg"))
	ground.set_shader_parameter("snow_nor",preload("res://assets_m8/world/world_snow_nor.jpg"))
	ground.set_shader_parameter("snow_rough",preload("res://assets_m8/world/world_snow_rough.jpg"))
	weather_mats.append(ground)
	build_ground(parent,ground)
	if not wv.is_empty():
		var water:=ShaderMaterial.new()
		water.shader=preload("res://water.gdshader")
		weather_mats.append(water)
		_create_mesh(parent,wv,wn,wc,wu,water,"ShorelineWater")
	base_weather_mats.assign(weather_mats)
	render_nature(parent)
	render_grass(parent)

func collect_decor(p:Vector2i,t:Dictionary,center:Vector2,rng:RandomNumberGenerator):
	# Per-cell deterministic decor: resource changes do not shift unrelated scenery.
	rng.seed=sim.seed_value*1973+p.x*92821+p.y*68917
	if t.trees>0 and t.seen:
		var number:=1
		if t.trees>=4 and density>0:number=2 if density==1 else 3
		for i in range(number):
			var x:float=center.x+rng.randf_range(-.24,.24)
			var z:float=center.y+rng.randf_range(-.24,.24)
			var scale:=rng.randf_range(.78,1.28)
			var deciduous:bool=rng.randf()<.18+maxf(0.,.65-float(t.height))*.30 and float(t.height)<.80
			var tint:=Color("#31593a").lerp(Color("#8d9852"),rng.randf_range(0,.72)) if not deciduous else Color("#4e793b").lerp(Color("#b1a957"),rng.randf_range(0,.66))
			tree_data.append([x,sample(x,z),z,scale,tint.to_html(false),rng.randf_range(0,TAU),"palm" if sim.culture=="river" and (p.x+2*p.y)%4!=0 else ("leaf" if deciduous else "pine"),rng.randi_range(0,2)+(10 if density==0 else 0)])
	var free:bool=t.seen and not t.water and not sim.occupied.has(p) and not sim.road_cells.has(p) and not sim.flags.has(p)
	if free:
		var chance:=rng.randf()
		if density>0:
			for dir in Hex.DIRS:
				if sim.tiles.has(p+dir) and sim.tiles[p+dir].water:
					var bank:=center.lerp(Hex.world(p+dir),.31)
					if density>=2 and chance>.52:reed_data.append([bank.x,bank.y,.8+chance*.35,chance*TAU])
					if density>=2 and chance<.45:
						for j in range(3):
							var pebble:=bank+Vector2.from_angle(j*2.1+chance)*.14
							detail_data.append([pebble.x,sample(pebble.x,pebble.y),pebble.y,.06+.035*j])
					for i in range(3):
						grass_data.append([bank.x+.1*sin(i*2.),bank.y+.1*cos(i*2.),1.08+i*.24,i*2.])
					break
		if t.rock and t.trees==0 and chance<.25:
			var x:float=center.x+rng.randf_range(-.30,.30)
			var z:float=center.y+rng.randf_range(-.30,.30)
			detail_data.append([x,sample(x,z),z,rng.randf_range(.12,.27)])
			if density==2:detail_data.append([x+.12,sample(x+.12,z+.09),z+.09,rng.randf_range(.06,.12)])
		if density>0:
			if chance<(.53 if density==1 else .74):
				var count:=2 if density==1 else 4
				for i in range(count):
					grass_data.append([center.x+rng.randf_range(-.37,.37),center.y+rng.randf_range(-.37,.37),rng.randf_range(.65,1.3),rng.randf_range(0,TAU)])
			if t.trees>0 and chance>.77 or t.trees==0 and chance>.82 and not t.rock:
				shrubs_data.append([center.x+rng.randf_range(-.29,.29),center.y+rng.randf_range(-.29,.29),rng.randf_range(.65,1.05),rng.randf_range(0,TAU)])
			if not t.rock and t.trees==0 and chance<(.18 if density==1 else .24):
				flowers_data.append([center.x+rng.randf_range(-.32,.32),center.y+rng.randf_range(-.32,.32),rng.randf_range(.6,1.15),rng.randf_range(0,TAU),["#fff1c8","#bc94ca","#f5bb3f","#e65735","#8eade3"][rng.randi_range(0,4)]])

				var bloom:Array=flowers_data.back()
				for j in range(2 if density==1 else 4):
					var angle:float=j*2.4+chance*91.
					var radius:float=.085+.043*j
					flowers_data.append([bloom[0]+radius*cos(angle),bloom[1]+radius*sin(angle),bloom[2]*(.52+.09*j),angle,bloom[4]])
			if density>=2 and t.trees>0 and chance<.42:
				fern_data.append([center.x+.24,center.y-.21,.78+chance,chance*TAU])
			if t.trees>0 and chance>.86:
				for side in [-1,1]:
					shrubs_data.append([center.x+side*.27,center.y+sin(chance*40.)*.21,.48+chance*.35,side*chance*6.])

func refresh_decor(parent:Node3D):
	# A tree harvest / road / flag changes only the visible vegetation layer.
	# Keep exact triangulation, water meshes, and picking cache in place.
	for node in parent.get_children():
		if str(node.name).begins_with("Nature-"):
			parent.remove_child(node);node.queue_free()
	tree_data.clear();grass_data.clear();reed_data.clear();fern_data.clear();shrubs_data.clear();flowers_data.clear()
	detail_data.clear();nature_batches.clear()
	weather_mats.assign(base_weather_mats)
	var rng:=RandomNumberGenerator.new()
	for p in revealed_cells:
		collect_decor(p,sim.tiles[p],Hex.world(p),rng)
	render_nature(parent);render_grass(parent)


func _create_mesh(parent:Node3D,v:PackedVector3Array,n:PackedVector3Array,c:PackedColorArray,uv:PackedVector2Array,m:Material,name:String):
	var arrays:Array=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=v
	arrays[Mesh.ARRAY_NORMAL]=n
	arrays[Mesh.ARRAY_COLOR]=c
	arrays[Mesh.ARRAY_TEX_UV]=uv
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var mi:=MeshInstance3D.new()
	mi.name=name
	mi.mesh=mesh
	mi.material_override=m
	parent.add_child(mi)

func get_nature_mesh(key:String)->Mesh:
	if nature_meshes.has(key):return nature_meshes[key]
	var parts:=key.split("-")
	var variant:=int(parts[1])
	var mesh:Mesh
	match parts[0]:
		"palm":mesh=mesh_builder.palm(variant,parts[2]=="leaf")
		"pine":mesh=mesh_builder.conifer(variant,parts[2]=="leaf")
		"leaf":mesh=mesh_builder.deciduous(variant,parts[2]=="leaf")
		"shrub":mesh=mesh_builder.shrub(variant)
		"reed":mesh=mesh_builder.reed()
		"fern":mesh=mesh_builder.fern()
		"grass":mesh=mesh_builder.grass(variant)
		"flower":mesh=mesh_builder.flower(variant)
		"stone":
			mesh=mesh_builder.boulder()
	nature_meshes[key]=mesh
	return mesh

var wind_materials:Dictionary={}
func render_nature(parent:Node3D):
	wind_materials.clear()
	var groups:Dictionary={}
	for t in tree_data:
		var s:float=t[3]
		var transform:=Transform3D(Basis(Vector3.UP,t[5]).scaled(Vector3.ONE*s),Vector3(t[0],t[1],t[2]))
		for part in ["trunk","leaf"]:
			var key:String="%s-%d-%s"%[t[6],t[7],part]
			if not groups.has(key):groups[key]=[[],[]]
			groups[key][0].append(transform)
			groups[key][1].append(Color.WHITE if part=="trunk" else Color(t[4]))
	for key in groups:
		_batch(parent,get_nature_mesh(key),groups[key][0],groups[key][1],1.0 if key.ends_with("-leaf") else -1.,key)
	var p:Array=[]
	var c:Array=[]
	for t in detail_data:
		p.append(Transform3D(Basis.from_scale(Vector3(t[3],t[3]*.58,t[3]*.8)),Vector3(t[0],t[1]+t[3]*.23,t[2])))
		c.append(Color("#a69d8c"))
	_batch(parent,get_nature_mesh("stone-0"),p,c,-1.,"stone-0")

func render_grass(parent:Node3D):
	for group in [["fern-0",fern_data,Color.WHITE],["reed-0",reed_data,Color.WHITE],["grass-0",grass_data,Color("#5a7438")],["shrub-0",shrubs_data,Color("#4c6c34")],["flower-0",flowers_data,Color.WHITE]]:
		var poses:Array=[]
		var colors:Array=[]
		for t in group[1]:
			poses.append(Transform3D(Basis(Vector3.UP,t[3]).scaled(Vector3.ONE*t[2]),Vector3(t[0],sample(t[0],t[1]),t[1])))
			colors.append(Color(t[4]) if t.size()>4 else group[2])
		_batch(parent,get_nature_mesh(group[0]),poses,colors,.15,group[0])

func _batch(parent:Node3D,mesh:Mesh,poses:Array,colors:Array,wind_layer:float=-1.,key:String=""):
	if poses.is_empty():return
	# Split big instance sets into spatial batches. The renderer can discard
	# entire distant chunks instead of drawing a map-wide multimesh.
	if poses.size()>128 and not key.contains("@"):
		var chunks:Dictionary={}
		for i in range(poses.size()):
			var pos:Vector3=poses[i].origin
			var cell:=Vector2i(floori(pos.x/16.),floori(pos.z/16.))
			if not chunks.has(cell):chunks[cell]=[[],[]]
			chunks[cell][0].append(poses[i])
			chunks[cell][1].append(colors[i])
		for cell in chunks:
			_batch(parent,mesh,chunks[cell][0],chunks[cell][1],wind_layer,key+"@"+str(cell.x)+"-"+str(cell.y))
		return
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_colors=true
	mm.mesh=mesh
	mm.instance_count=poses.size()
	for i in range(poses.size()):
		mm.set_instance_transform(i,poses[i]);mm.set_instance_color(i,colors[i])
	var mi:=MultiMeshInstance3D.new()
	mi.multimesh=mm
	mi.name="Nature-"+key
	mi.extra_cull_margin=.20
	nature_batches.append({"key":key,"mesh":mesh,"poses":poses,"colors":colors})
	if key.begins_with("stone-"):
		if not wind_materials.has("stone"):
			var rock_mat:=ShaderMaterial.new()
			rock_mat.shader=preload("res://boulder.gdshader")
			rock_mat.set_shader_parameter("rock_diff",preload("res://assets_m8/world/world_rock_diff.jpg"))
			rock_mat.set_shader_parameter("rock_nor",preload("res://assets_m8/world/world_rock_nor.jpg"))
			rock_mat.set_shader_parameter("rock_rough",preload("res://assets_m8/world/world_rock_rough.jpg"))
			wind_materials["stone"]=rock_mat
		mi.material_override=wind_materials["stone"]
	elif wind_layer>=0.:
		var tex_key:String="none"
		if key.begins_with("pine-"):tex_key="pine"
		elif key.begins_with("leaf-") or key.begins_with("shrub-"):tex_key="leaf"
		elif key.begins_with("grass-"):tex_key="grass"
		var mat_key:String="%s_%.2f"%[tex_key,wind_layer]
		if not wind_materials.has(mat_key):
			var m:=ShaderMaterial.new()
			m.shader=preload("res://foliage.gdshader")
			m.set_shader_parameter("layer",wind_layer)
			m.set_shader_parameter("winter",sim.get_meta("winter",false) if sim is Object else false)
			if tex_key=="pine":
				m.set_shader_parameter("use_tex",true)
				m.set_shader_parameter("albedo_tex",preload("res://assets_m8/world/foliage_pine_card.png"))
			elif tex_key=="leaf":
				m.set_shader_parameter("use_tex",true)
				m.set_shader_parameter("albedo_tex",preload("res://assets_m8/world/foliage_leaf_card.png"))
			elif tex_key=="grass":
				m.set_shader_parameter("use_tex",true)
				m.set_shader_parameter("albedo_tex",preload("res://assets_m8/world/foliage_grass_card.png"))
			weather_mats.append(m)
			wind_materials[mat_key]=m
		mi.material_override=wind_materials[mat_key]
		if wind_layer<.5:mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	else:
		if key.contains("trunk"):
			if not wind_materials.has("trunk"):
				var m:=StandardMaterial3D.new()
				m.albedo_texture=preload("res://assets_m8/world/world_bark_diff.jpg")
				m.albedo_color=Color("#826952")
				m.normal_enabled=true
				m.normal_texture=preload("res://assets_m8/world/world_bark_nor.jpg")
				m.roughness_texture=preload("res://assets_m8/world/world_bark_rough.jpg")
				m.roughness=0.92
				wind_materials["trunk"]=m
			mi.material_override=wind_materials["trunk"]
		else:
			var m:=StandardMaterial3D.new()
			m.vertex_color_use_as_albedo=true
			m.roughness=.91
			mi.material_override=m
	parent.add_child(mi)

func export_geometry(path:String):
	var verts:Array=[]
	var cols:Array=[]
	for mesh in chunks.values():
		var surface:Array=mesh.surface_get_arrays(0)
		for p in surface[Mesh.ARRAY_VERTEX]:verts.append([p.x,p.y,p.z])
		for color in surface[Mesh.ARRAY_COLOR]:cols.append(color.to_html(false))
	var f:=FileAccess.open(path,FileAccess.WRITE)
	var data: Array=[]
	for batch in nature_batches:
		var mesh:Mesh=batch.mesh
		var arrays:=mesh.surface_get_arrays(0)
		var positions: Array=[]
		for q in arrays[Mesh.ARRAY_VERTEX]:positions.append([q.x,q.y,q.z])
		var indices: Array=[]
		if arrays[Mesh.ARRAY_INDEX]!=null:
			for i in arrays[Mesh.ARRAY_INDEX]:indices.append(i)
		var vertex_colors:Array=[]
		if arrays[Mesh.ARRAY_COLOR]!=null:
			for q in arrays[Mesh.ARRAY_COLOR]:vertex_colors.append(q.to_html(false))
		var instance_data:Array=[]
		for i in range(batch.poses.size()):
			var tr:Transform3D=batch.poses[i]
			instance_data.append({"origin":[tr.origin.x,tr.origin.y,tr.origin.z],"basis":[[tr.basis.x.x,tr.basis.x.y,tr.basis.x.z],[tr.basis.y.x,tr.basis.y.y,tr.basis.y.z],[tr.basis.z.x,tr.basis.z.y,tr.basis.z.z]],"color":batch.colors[i].to_html(false)})
		data.append({"key":batch.key,"vertices":positions,"indices":indices,"vertex_colors":vertex_colors,"instances":instance_data})
	f.store_string(JSON.stringify({"vertices":verts,"colors":cols,"trees":tree_data,"water":water_data,"rocks":detail_data,"grass":grass_data,"nature_batches":data}))
