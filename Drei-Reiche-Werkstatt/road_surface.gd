extends RefCounted

static func patch(landscape,strip:SurfaceTool,a:Vector2,b:Vector2,steps:int,irregular:bool=false):
	var direction:Vector2=(b-a).normalized()
	var side:=Vector2(-direction.y,direction.x)
	for i in range(steps):
		for j in range(3):
			var pts:Array=[]
			for t in [float(i)/steps,float(i+1)/steps]:
				var p:=a.lerp(b,t)
				var width:=.184
				if irregular:p+=side*sin(t*PI)*.056*sin(a.x*4.+b.y*2.)
				if irregular:width+=sin(t*PI)*(.02*sin(p.x*19.7+p.y*7.7)+.012*sin(p.y*37.2+p.x*3.1))
				for w in [float(j)/3.,float(j+1)/3.]:
					pts.append(p+side*width*(w*2.-1.))
			for k in [0,2,3,0,3,1]:
				var q:Vector2=pts[k]
				strip.set_uv(Vector2((i+(1 if k>=2 else 0))/float(steps),(j+k%2)/3.))
				strip.set_normal(landscape.normal(q.x,q.y))
				strip.add_vertex(Vector3(q.x,landscape.sample(q.x,q.y)+.062,q.y))

static func joint(landscape,strip:SurfaceTool,p:Vector2):
	for i in range(12):
		var a:=p+Vector2(cos(i*TAU/12),sin(i*TAU/12))*.205
		var b:=p+Vector2(cos((i+1)*TAU/12),sin((i+1)*TAU/12))*.205
		for q in [p,a,b]:
			strip.set_uv(Vector2(.5,.5))
			strip.set_normal(landscape.normal(q.x,q.y))
			strip.add_vertex(Vector3(q.x,landscape.sample(q.x,q.y)+.064,q.y))

