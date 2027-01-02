extends RefCounted

static func patch(landscape,strip:SurfaceTool,a:Vector2,b:Vector2,steps:int,irregular:bool=false):
	var direction:Vector2=(b-a).normalized()
	var side:=Vector2(-direction.y,direction.x)
	var base_width:float=0.115 if irregular else 0.132
	for i in range(steps):
		for j in range(3):
			var pts:Array=[]
			for t in [float(i)/steps,float(i+1)/steps]:
				var p:=a.lerp(b,t)
				var width:=base_width
				if irregular:p+=side*sin(t*PI)*.038*sin(a.x*4.+b.y*2.)
				if irregular:width+=sin(t*PI)*(.014*sin(p.x*19.7+p.y*7.7)+.009*sin(p.y*37.2+p.x*3.1))
				for w in [float(j)/3.,float(j+1)/3.]:
					pts.append(p+side*width*(w*2.-1.))
			for k in [0,2,3,0,3,1]:
				var q:Vector2=pts[k]
				strip.set_uv(Vector2((i+(1 if k>=2 else 0))/float(steps),(j+k%2)/3.))
				strip.set_normal(landscape.normal(q.x,q.y))
				strip.add_vertex(Vector3(q.x,landscape.sample(q.x,q.y)+.018,q.y))

static func joint(landscape,strip:SurfaceTool,p:Vector2):
	for i in range(12):
		var a:=p+Vector2(cos(i*TAU/12),sin(i*TAU/12))*.132
		var b:=p+Vector2(cos((i+1)*TAU/12),sin((i+1)*TAU/12))*.132
		for idx in range(3):
			var q:Vector2=[p,a,b][idx]
			strip.set_uv(Vector2(.5,.5) if idx==0 else Vector2(.5,0.92))
			strip.set_normal(landscape.normal(q.x,q.y))
			strip.add_vertex(Vector3(q.x,landscape.sample(q.x,q.y)+.020,q.y))
