extends RefCounted
# Original procedural tree, branch and understory mesh library. Local meshes reused for each instance.
var rng:=RandomNumberGenerator.new()
var shade_rng:=RandomNumberGenerator.new()
var cluster_rng:=RandomNumberGenerator.new()
var st:SurfaceTool

func begin(seed_value:int):
	rng.seed=seed_value
	shade_rng.seed=seed_value+23890
	cluster_rng.seed=seed_value+67432
	st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

func tri(a:Vector3,b:Vector3,c:Vector3,color:Color):
	var normal:Vector3=(c-a).cross(b-a).normalized()
	for v in [a,b,c]:
		st.set_normal(normal)
		st.set_color(color)
		st.add_vertex(v)

func tube(a:Vector3,b:Vector3,ra:float,rb:float,sides:int,color:Color):
	var s_count:=maxi(sides,8) if sides>=6 else sides
	var d:Vector3=(b-a).normalized()
	var ref:=Vector3.UP if absf(d.dot(Vector3.UP))<.95 else Vector3.RIGHT
	var u:=d.cross(ref).normalized()
	var v:=d.cross(u).normalized()
	var slope:float=(ra-rb)/maxf(a.distance_to(b),.001)
	for i in range(s_count):
		var angle:=TAU*i/s_count
		var next:=TAU*(i+1)/s_count
		var q:Vector3=u*cos(angle)+v*sin(angle)
		var r:Vector3=u*cos(next)+v*sin(next)
		var nq:Vector3=(q+d*slope).normalized()
		var nr:Vector3=(r+d*slope).normalized()
		var col:Color=color.lightened(shade_rng.randf_range(-.06,.06))
		var p0:=a+q*ra;var p1:=b+q*rb;var p2:=b+r*rb;var p3:=a+r*ra
		for item in [[p0,nq],[p1,nq],[p2,nr],[p0,nq],[p2,nr],[p3,nr]]:
			st.set_normal(item[1]);st.set_color(col);st.add_vertex(item[0])

# Flattened, irregular needles on an outward/upturned branch. Two lobes on each side.
func bough(a:Vector3,b:Vector3,w:float,depth:float,col:Color):
	var direction:Vector3=(b-a).normalized()
	var side:Vector3=direction.cross(Vector3.UP).normalized()
	if side.length()<.1: side=Vector3.RIGHT
	var midpoint:=a.lerp(b,.47)
	var top:=midpoint+Vector3.UP*depth
	var bottom:=midpoint-Vector3.UP*depth*.35
	var left:=midpoint+side*w
	var right:=midpoint-side*w
	var edge: Array=[a,left,b,right]
	for i in range(4):
		var q:Vector3=edge[i]
		var r:Vector3=edge[(i+1)%4]
		var tint:=col.lightened(shade_rng.randf_range(-.13,.14))
		tri(top,r,q,tint)
		tri(bottom,q,r,tint.darkened(.16))
	for side_sign in [-1,1]:
		var origin:=a.lerp(b,.25)
		var tip:Vector3=a.lerp(b,.76)+side*side_sign*w*.82+Vector3.UP*.025
		var m:=origin.lerp(tip,.5)
		var s:=side*.22*w
		tri(origin,m+s+Vector3.UP*depth*.45,tip,col.lightened(.10))
		tri(origin,tip,m-s,col.darkened(.08))
		tri(tip,m+s+Vector3.UP*depth*.45,origin,col.lightened(.08))
		tri(tip,origin,m-s,col.darkened(.08))

func conifer(variant:int,leaves:bool)->ArrayMesh:
	begin(131+(variant%10)*83)
	var simple:bool=variant>=10
	var form:=variant%3
	var h:float=rng.randf_range(1.7,2.1)*[1.10,.86,1.0][form]
	var lean:=Vector3(rng.randf_range(-.10,.10),0,rng.randf_range(-.10,.10))
	var ph:=rng.randf()*TAU
	if not leaves:
		for i in range(6):
			var t:=float(i)/6
			var u:=float(i+1)/6
			tube(Vector3.UP*h*t+lean*t*t,Vector3.UP*h*u+lean*u*u,.075*(1-t)+.008,.075*(1-u)+.008,6,Color("#795d3e"))
	for level in range(5 if simple else 7):
		var f:=.22+level*(.155 if simple else .103)
		var center:=Vector3.UP*h*f+lean*f*f
		var radius:float=.50*pow(1.-f,[1.34,.83,1.02][form])*[.91,1.20,1.0][form]*rng.randf_range(.85,1.15)
		var count:=4 if simple else (6 if level<4 else 5)
		for i in range(count):
			var angle:=ph+i*TAU/count+level*1.41+rng.randf_range(-.28,.28)
			var dir:=Vector3(cos(angle),0,sin(angle))
			var length:=radius*rng.randf_range(.78,1.26)
			var tip:=center+dir*length+Vector3.UP*(rng.randf_range(-.045,.085)-(1.-f)*.10 if form==1 else rng.randf_range(-.045,.085))
			if not leaves:tube(center,tip,.024*(1-f)+.008,.005,4,Color("#6b513c"))
			else:
				var col:=Color("#d4e5c4").lightened(level*.023)
				# Full bough plus forward-pointing side sprays; not nested cones.
				bough(center+dir*.035,tip,.10*(1-f)+.035,.065+length*.10,col)
				for k in ([] if simple else [-1,1]):
					var side:Vector3=Vector3(-dir.z,0,dir.x)*k
					var a:=center.lerp(tip,.28)
					var b:Vector3=center.lerp(tip,.86)+side*length*.38+Vector3.UP*.025
					bough(a,b,.055+length*.055,.045+length*.04,col.lightened(.05))
	if leaves:
		for i in range(5):
			var dir:=Vector3(cos(ph+i*TAU/5),0,sin(ph+i*TAU/5))
			bough(Vector3.UP*h*.82+lean*.67,Vector3.UP*h*.99+lean+dir*.04,.045,.045,Color("#e4efd7"))
	return st.commit()

func cluster(center:Vector3,radius:Vector3,col:Color,segments:int=7,rings:int=4):
	var points: Array=[]
	for j in range(rings+1):
		var v:=float(j)/rings*PI
		var row:Array=[]
		for i in range(segments):
			var u:=TAU*i/segments
			var scale:=1. if j==0 or j==rings else cluster_rng.randf_range(.82,1.16)
			row.append(center+Vector3(cos(u)*sin(v)*radius.x*scale,cos(v)*radius.y*scale,sin(u)*sin(v)*radius.z*scale))
		points.append(row)
	for j in range(rings):
		for i in range(segments):
			var k: int=(i+1)%segments
			var tint:=col.lightened(shade_rng.randf_range(-.13,.13))
			for v:Vector3 in [points[j][i],points[j+1][i],points[j+1][k],points[j][i],points[j+1][k],points[j][k]]:
				var normal:=((v-center)/radius).normalized()
				st.set_normal(normal)
				st.set_color(tint.darkened(.21-.18*normal.y))
				st.add_vertex(v)

func deciduous(variant:int,leaves:bool)->ArrayMesh:
	begin(911+(variant%10)*67)
	var simple:bool=variant>=10
	var form:=variant%3
	var h:float=rng.randf_range(1.45,1.8)*[1.12,.91,1.0][form]
	var lean:=Vector3(rng.randf_range(-.12,.12),0,rng.randf_range(-.12,.12))
	var ph:=rng.randf()*TAU
	if not leaves:tube(Vector3.ZERO,Vector3.UP*h*.83+lean,.085,.025,7,Color("#887156"))
	for i in range(6 if simple else 9):
		var a:=ph+i*2.399
		var f:=rng.randf_range(.45,.75)
		var origin:=Vector3.UP*h*f+lean*f
		var r:float=rng.randf_range(.20,.42)*[.68,1.22,1.0][form]
		var tip:=Vector3(cos(a)*r,h*(f+.18),sin(a)*r)+lean
		# Both leaf and trunk passes consume exactly the same shape randoms.
		var crown:=Vector3(rng.randf_range(.19,.28),rng.randf_range(.20,.32),rng.randf_range(.19,.28))
		if not leaves:tube(origin,tip,.035,.01,5,Color("#7c654b"))
		else:cluster(tip,crown,Color("#c6dac0").lerp(Color("#e1d5a5"),.20 if form==1 else .0),7 if simple else 12,5 if simple else 8)
		if leaves and not simple:crown_sprays(tip,crown)
	if leaves:cluster(Vector3.UP*h+lean,Vector3(.28,.28,.26),Color("#e0eccc"),7 if simple else 12,5 if simple else 8)
	return st.commit()

func shrub(variant:int)->ArrayMesh:
	begin(400+variant)
	for i in range(6):
		var dir:=Vector3(cos(i*2.4),0,sin(i*2.4))
		var center:=dir*rng.randf_range(.05,.17)+Vector3.UP*rng.randf_range(.10,.18)
		cluster(center,Vector3(.12,.12,.12),Color("#c4d6aa"),8,5)
	return st.commit()

func grass(variant:int)->ArrayMesh:
	begin(808+variant)
	for i in range(12):
		var a:=i*2.399
		var dir:=Vector3(cos(a),0,sin(a))
		var side:=Vector3(-dir.z,0,dir.x)
		var h:=rng.randf_range(.10,.24)
		var root:=dir*rng.randf_range(0,.14)
		var mid:=root+Vector3.UP*h*.55+dir*.022
		var tip:=root+Vector3.UP*h+dir*.09
		var col:=Color("#d5e0bb").lightened(rng.randf_range(-.08,.12))
		for pair in [[root-side*.016,root+side*.016,mid+side*.009],[root-side*.016,mid+side*.009,mid-side*.009],[mid-side*.009,mid+side*.009,tip]]:
			tri(pair[0],pair[1],pair[2],col)
			tri(pair[2],pair[1],pair[0],col)
	return st.commit()

func flower(variant:int)->ArrayMesh:
	begin(500+variant)
	for i in range(3):
		var root:=Vector3(cos(i*2.4)*.06,0,sin(i*2.4)*.06)
		var top:=root+Vector3.UP*rng.randf_range(.09,.17)
		tube(root,top,.008,.005,4,Color("#598348"))
		for j in range(5):
			var d:=Vector3(cos(j*TAU/5),.05,sin(j*TAU/5))
			var e:=Vector3(-d.z,0,d.x)
			tri(top,top+d*.035+e*.017,top+d*.045,Color.WHITE)
			tri(top,top+d*.045,top+d*.035-e*.017,Color.WHITE)
			tri(top,top+d*.045,top+d*.035+e*.017,Color.WHITE)
			tri(top,top+d*.035-e*.017,top+d*.045,Color.WHITE)
	return st.commit()

# Short sprays at the crown outline, seeded separately from the branch layout.
func crown_sprays(center:Vector3,radius:Vector3):
	for i in range(44):
		var a:=i*2.39996
		var vertical:=cluster_rng.randf_range(-.86,.94)
		var ray:=Vector3(cos(a),0,sin(a))*sqrt(1.-vertical*vertical)+Vector3.UP*vertical
		var stem:=center+radius*ray*.83
		var tangent:=Vector3(-sin(a),0,cos(a))
		var tint:=Color("#9db662").lerp(Color("#e2e8ad"),cluster_rng.randf_range(.15,.95))
		for sign_value in [-1,1]:
			var mid:Vector3=stem+ray*.057+tangent*.026*sign_value
			var tip:Vector3=stem+ray*.104+tangent*.06*sign_value+Vector3.UP*cluster_rng.randf_range(-.035,.035)
			var width:=tangent*.036+Vector3.UP*.021
			tri(stem,mid+width,tip,tint)
			tri(stem,tip,mid-width,tint.darkened(.13))

func palm(variant:int,leaves:bool)->ArrayMesh:
	begin(723+variant)
	var h:=1.26+float(variant%3)*.14
	var lean:=Vector3(.19,0,.085)
	var top:=Vector3.UP*h+lean
	if not leaves:
		for i in range(13):
			var t:=i/13.
			var u:=(i+1)/13.
			tube(Vector3.UP*h*t+lean*t*t,Vector3.UP*h*u+lean*u*u,.083-.03*t,.058-.021*t,8,Color("#99704a"))
	else:
		for i in range(14):
			var a:=i*2.399
			var across:=Vector3(cos(a),0,sin(a))
			var lateral:=Vector3(-across.z,0,across.x)
			var reach:=.57+.12*sin(i*1.7)
			var lift:=.12+float(i%4)*.14
			var previous:=top
			for j in range(1,11):
				var t:=j*.1
				var next:=top+across*reach*t+Vector3.UP*(lift*t+.135*sin(t*PI)-.39*t*t)
				var w:=.105*sin(t*2.92)
				var color:=Color("#fff6a1").darkened(.35*(1.-t))
				for side in [-1,1]:
					var tip:Vector3=next+lateral*w*side+across*w*.45-Vector3.UP*w*.49
					tri(previous,tip,next,color)
					tri(previous,previous.lerp(tip,.8)+lateral*w*.36*side,tip,color.darkened(.13))
				previous=next
	return st.commit()

func reed()->ArrayMesh:
	begin(722)
	for i in 5:
		var dir:=Vector3(cos(2.4*i),0,sin(2.4*i))
		var root:=dir*.068
		var tip:=dir*.098+Vector3.UP*(.33+.046*(i%3))
		tube(root,tip,.008,.005,4,Color("#92a84c"))
		if i%2==0:tube(tip-Vector3.UP*.085,tip,.017,.013,6,Color("#884824"))
		var side:=dir.cross(Vector3.UP)*.02
		var point:=root+dir*.14+Vector3.UP*.25
		tri(root-side,root+side,point,Color("#8da14d"))
		tri(root+side,root-side,point,Color("#8da14d"))
	return st.commit()

func fern()->ArrayMesh:
	begin(823)
	for i in 6:
		var dir:=Vector3(cos(2.4*i),0,sin(2.4*i))
		var side:=dir.cross(Vector3.UP)
		var spine:=dir*.23+Vector3.UP*(.13+.045*(i%3))
		tube(Vector3.ZERO,spine,.005,.002,3,Color("#709645"))
		for j in 5:
			var base:=spine*(.18+.15*j)
			for sign_x in [-1.,1.]:
				var end:Vector3=base+side*sign_x*(.07-.009*j)+dir*.061
				var tint:=Color("#488443").lightened(.05*j)
				tri(base,base+spine*.15,end,tint)
				tri(end,base+spine*.15,base,tint)
	return st.commit()
