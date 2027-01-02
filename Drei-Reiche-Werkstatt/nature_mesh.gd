extends RefCounted
# Realistic procedural + alpha-cutout botanical mesh library. Local meshes reused via MultiMesh.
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

func tri(a:Vector3,b:Vector3,c:Vector3,color:Color,ua:=Vector2.ZERO,ub:=Vector2(1,0),uc:=Vector2(0,1)):
	var normal:Vector3=(c-a).cross(b-a).normalized()
	var pts:=[a,b,c]
	var uvs:=[ua,ub,uc]
	for i in range(3):
		st.set_normal(normal)
		st.set_color(color)
		st.set_uv(uvs[i])
		st.add_vertex(pts[i])

func card(p0:Vector3,p1:Vector3,p2:Vector3,p3:Vector3,color:Color,nrm_override:=Vector3.ZERO):
	var n:Vector3=nrm_override if nrm_override.length_squared()>0.01 else (p2-p0).cross(p1-p0).normalized()
	if n.length_squared()<0.01:n=Vector3.UP
	# Quad p0(0,1)-p1(1,1)-p2(1,0)-p3(0,0)
	var verts:=[p0,p1,p2,p0,p2,p3]
	var uvs:=[Vector2(0,1),Vector2(1,1),Vector2(1,0),Vector2(0,1),Vector2(1,0),Vector2(0,0)]
	for i in range(6):
		st.set_normal(n)
		st.set_color(color)
		st.set_uv(uvs[i])
		st.add_vertex(verts[i])

func tube(a:Vector3,b:Vector3,ra:float,rb:float,sides:int,color:Color,v0:float=0.0,v1:float=1.0):
	var s_count:=maxi(sides,6) if sides>=5 else sides
	var d:Vector3=(b-a).normalized()
	var ref:=Vector3.UP if absf(d.dot(Vector3.UP))<.95 else Vector3.RIGHT
	var u:=d.cross(ref).normalized()
	var v:=d.cross(u).normalized()
	var slope:float=(ra-rb)/maxf(a.distance_to(b),.001)
	for i in range(s_count):
		var f0:=float(i)/s_count
		var f1:=float(i+1)/s_count
		var angle:=TAU*f0
		var next:=TAU*f1
		var q:Vector3=u*cos(angle)+v*sin(angle)
		var r:Vector3=u*cos(next)+v*sin(next)
		var nq:Vector3=(q+d*slope).normalized()
		var nr:Vector3=(r+d*slope).normalized()
		var col:Color=color.lightened(shade_rng.randf_range(-.05,.05))
		var p0:=a+q*ra;var p1:=b+q*rb;var p2:=b+r*rb;var p3:=a+r*ra
		var items:=[[p0,nq,Vector2(f0*2.,v0)],[p1,nq,Vector2(f0*2.,v1)],[p2,nr,Vector2(f1*2.,v1)],[p0,nq,Vector2(f0*2.,v0)],[p2,nr,Vector2(f1*2.,v1)],[p3,nr,Vector2(f1*2.,v0)]]
		for item in items:
			st.set_normal(item[1]);st.set_color(col);st.set_uv(item[2]);st.add_vertex(item[0])

func conifer(variant:int,leaves:bool)->ArrayMesh:
	begin(131+(variant%10)*83)
	var simple:bool=variant>=10
	var form:=variant%3
	var h:float=rng.randf_range(2.25,2.85)*[1.12,.90,1.02][form]
	var lean:=Vector3(rng.randf_range(-.09,.09),0,rng.randf_range(-.09,.09))
	var ph:=rng.randf()*TAU
	if not leaves:
		for i in range(6):
			var t:=float(i)/6.
			var u:=float(i+1)/6.
			var r0:=.082*(1.-t*.90)+.012
			var r1:=.082*(1.-u*.90)+.012
			tube(Vector3.UP*h*t+lean*t*t,Vector3.UP*h*u+lean*u*u,r0,r1,6,Color("#8a735c"),t*4.,u*4.)
	var levels:=6 if simple else 9
	for level in range(levels):
		var f:=.18+float(level)/float(levels)*0.76
		var center:=Vector3.UP*h*f+lean*f*f
		var radius:float=(0.68*pow(1.0-f*0.88,[1.20,.88,1.04][form])+0.10)*[.94,1.16,1.0][form]*rng.randf_range(.88,1.12)
		var count:=4 if simple else (6 if level<5 else 5)
		for i in range(count):
			var angle:=ph+i*TAU/count+level*1.37+rng.randf_range(-.26,.26)
			var dir:=Vector3(cos(angle),0,sin(angle))
			var side:=Vector3(-dir.z,0,dir.x)
			var length:=radius*rng.randf_range(.82,1.18)
			var droop:=-(1.0-f)*0.16+rng.randf_range(-.04,.06)
			var tip:=center+dir*length+Vector3.UP*droop
			if not leaves:continue
			var hw:=length*0.44
			var tilt:=Vector3.UP*0.09
			var col:=Color("#c4d8b4").lightened(f*0.14+shade_rng.randf_range(-.08,.08))
			var nrm:=(dir*0.45+Vector3.UP*0.88).normalized()
			# Horizontal/drooping needle bough card + crossed vertical ridge card for 3D fullness
			card(center-side*hw*0.55,center+side*hw*0.55,tip+side*hw*0.85,tip-side*hw*0.85,col,nrm)
			if not simple:
				var mid:=center.lerp(tip,0.45)
				card(center-tilt*0.5,center+tilt*1.4,tip+tilt*0.9,tip-tilt*0.4,col.darkened(0.08),(side+Vector3.UP*0.5).normalized())
	if leaves:
		# Crown leader spire
		for i in range(3):
			var a:=ph+i*TAU/3.
			var side:=Vector3(-sin(a),0,cos(a))*0.15
			var base:=Vector3.UP*h*0.82+lean*0.67
			var top:=Vector3.UP*h*1.04+lean
			card(base-side,base+side,top+side*0.4,top-side*0.4,Color("#d8e6c8"),Vector3.UP)
	return st.commit()

func deciduous(variant:int,leaves:bool)->ArrayMesh:
	begin(307+(variant%10)*97)
	var simple:bool=variant>=10
	var h:float=rng.randf_range(2.05,2.65)
	var fork_h:float=h*rng.randf_range(.32,.42)
	var lean:=Vector3(rng.randf_range(-.08,.08),0,rng.randf_range(-.08,.08))
	var fork:=Vector3.UP*fork_h+lean*0.35
	var limbs:Array=[]
	var limb_count:=4 if simple else 6
	var ph:=rng.randf()*TAU
	for i in range(limb_count):
		var a:=ph+i*TAU/limb_count+rng.randf_range(-.30,.30)
		var spread:=rng.randf_range(.36,.68)
		var tip:=fork+Vector3(cos(a)*spread,rng.randf_range(.42,.92),sin(a)*spread)
		limbs.append([fork,tip,a])
	if not leaves:
		# Root flare & tapered trunk
		tube(Vector3(0,-0.04,0),Vector3.UP*fork_h*0.35+lean*0.1,.135,.092,7,Color("#8a745d"),0.,1.2)
		tube(Vector3.UP*fork_h*0.35+lean*0.1,fork,.092,.068,7,Color("#8a745d"),1.2,2.8)
		for limb in limbs:
			var mid:Vector3=limb[0].lerp(limb[1],0.5)+Vector3(0,0.07,0)
			tube(limb[0],mid,.052,.034,5,Color("#7d6750"),0.,1.5)
			tube(mid,limb[1],.034,.014,4,Color("#75604a"),1.5,3.0)
	else:
		# Airy multi-layered crown of crossed alpha-cutout leaf cluster cards
		var centers:Array=[fork+Vector3.UP*(h-fork_h)*0.68]
		for limb in limbs:
			centers.append(limb[1])
			centers.append(limb[0].lerp(limb[1],0.68)+Vector3.UP*0.18)
		var cards_per_center:=3 if simple else 4
		for c_idx in range(centers.size()):
			var ctr:Vector3=centers[c_idx]
			for k in range(cards_per_center):
				var yaw:=cluster_rng.randf()*TAU
				var pitch:=cluster_rng.randf_range(-0.65,0.65)
				var r_w:=cluster_rng.randf_range(0.32,0.52)
				var r_h:=r_w*cluster_rng.randf_range(0.85,1.15)
				var off:=Vector3(cluster_rng.randf_range(-.18,.18),cluster_rng.randf_range(-.14,.20),cluster_rng.randf_range(-.18,.18))
				var pos:=ctr+off
				var basis:=Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch)
				var right:=basis.x*r_w
				var up:=basis.y*r_h
				var nrm:=((pos-fork).normalized()*0.55+Vector3.UP*0.65).normalized()
				var col:=Color("#d8e4c2").lightened(shade_rng.randf_range(-.12,.14))
				card(pos-right-up,pos+right-up,pos+right+up,pos-right+up,col,nrm)
	return st.commit()

func shrub(variant:int)->ArrayMesh:
	begin(611+variant*31)
	for i in range(10):
		var a:=i*2.399+rng.randf_range(-.25,.25)
		var r:=rng.randf_range(.05,.18)
		var pos:=Vector3(cos(a)*r,rng.randf_range(.10,.20),sin(a)*r)
		var basis:=Basis(Vector3.UP,a+rng.randf_range(-.5,.5))*Basis(Vector3.RIGHT,rng.randf_range(-.55,.55))
		var rw:=rng.randf_range(.13,.21)
		var rh:=rw*rng.randf_range(.85,1.1)
		var col:=Color("#c8d8b0").lightened(shade_rng.randf_range(-.10,.10))
		card(pos-basis.x*rw-basis.y*rh,pos+basis.x*rw-basis.y*rh,pos+basis.x*rw+basis.y*rh,pos-basis.x*rw+basis.y*rh,col,(pos.normalized()+Vector3.UP).normalized())
	return st.commit()

func grass(variant:int)->ArrayMesh:
	begin(808+variant)
	for i in range(3):
		var a:=i*TAU/3.0+rng.randf_range(-.25,.25)
		var dir:=Vector3(cos(a),0,sin(a))
		var w:=rng.randf_range(.14,.21)
		var h:=rng.randf_range(.13,.21)
		var col:=Color("#d2dcb6").lightened(rng.randf_range(-.08,.08))
		card(-dir*w,dir*w,dir*w+Vector3.UP*h,-dir*w+Vector3.UP*h,col,Vector3.UP)
	return st.commit()

func flower(variant:int)->ArrayMesh:
	begin(500+variant)
	for i in range(3):
		var root:=Vector3(cos(i*2.4)*.055,0,sin(i*2.4)*.055)
		var top:=root+Vector3.UP*rng.randf_range(.08,.14)
		tube(root,top,.006,.004,4,Color("#598348"))
		for j in range(5):
			var d:=Vector3(cos(j*TAU/5),.05,sin(j*TAU/5))
			var e:=Vector3(-d.z,0,d.x)
			tri(top,top+d*.028+e*.014,top+d*.036,Color.WHITE)
			tri(top,top+d*.036,top+d*.028-e*.014,Color.WHITE)
	return st.commit()

func boulder()->ArrayMesh:
	begin(917)
	# Angular faceted rock polyhedron (not a smooth sphere)
	var rings:=4
	var segs:=7
	var pts:Array=[]
	for j in range(rings+1):
		var v:=float(j)/rings*PI
		var row:Array=[]
		for i in range(segs):
			var u:=TAU*float(i)/segs
			var jitter:=1.0 if (j==0 or j==rings) else rng.randf_range(0.72,1.22)
			var vx:=cos(u)*sin(v)*jitter
			var vy:=cos(v)*0.72*jitter
			var vz:=sin(u)*sin(v)*jitter
			row.append(Vector3(vx,vy,vz))
		pts.append(row)
	for j in range(rings):
		for i in range(segs):
			var k:=(i+1)%segs
			tri(pts[j][i],pts[j+1][i],pts[j+1][k],Color.WHITE)
			tri(pts[j][i],pts[j+1][k],pts[j][k],Color.WHITE)
	return st.commit()

func palm(variant:int,leaves:bool)->ArrayMesh:
	begin(723+variant)
	var h:=1.85+float(variant%3)*.22
	var lean:=Vector3(.26,0,.11)
	var top:=Vector3.UP*h+lean
	if not leaves:
		for i in range(12):
			var t:=float(i)/12.
			var u:=float(i+1)/12.
			tube(Vector3.UP*h*t+lean*t*t,Vector3.UP*h*u+lean*u*u,.095-.035*t,.068-.024*t,7,Color("#99704a"),t*5.,u*5.)
	else:
		for i in range(14):
			var a:=i*2.399
			var across:=Vector3(cos(a),0,sin(a))
			var lateral:=Vector3(-across.z,0,across.x)
			var reach:=.78+.16*sin(i*1.7)
			var lift:=.15+float(i%4)*.18
			var previous:=top
			for j in range(1,9):
				var t:=float(j)/8.
				var next:=top+across*reach*t+Vector3.UP*(lift*t+.16*sin(t*PI)-.48*t*t)
				var w:=.13*sin(t*2.92)
				var color:=Color("#c8d88a").darkened(.32*(1.-t))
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
		var tip:=dir*.098+Vector3.UP*(.30+.045*(i%3))
		tube(root,tip,.007,.004,4,Color("#889e48"))
		if i%2==0:tube(tip-Vector3.UP*.075,tip,.014,.011,6,Color("#784020"))
		var side:=dir.cross(Vector3.UP)*.018
		var point:=root+dir*.13+Vector3.UP*.22
		tri(root-side,root+side,point,Color("#839848"))
	return st.commit()

func fern()->ArrayMesh:
	begin(823)
	for i in 6:
		var dir:=Vector3(cos(2.4*i),0,sin(2.4*i))
		var side:=dir.cross(Vector3.UP)
		var spine:=dir*.22+Vector3.UP*(.12+.04*(i%3))
		tube(Vector3.ZERO,spine,.004,.002,3,Color("#668b3e"))
		for j in 5:
			var base:=spine*(.18+.15*j)
			for sign_x in [-1.,1.]:
				var end:Vector3=base+side*sign_x*(.065-.008*j)+dir*.055
				var tint:=Color("#4a7e3d").lightened(.05*j)
				tri(base,base+spine*.15,end,tint)
	return st.commit()
