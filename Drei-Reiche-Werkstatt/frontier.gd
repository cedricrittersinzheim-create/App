extends RefCounted

# A single mesh per territory. Move shared markers slightly inward to separate rival colours.
static func draw(parent:Node3D,edges:Array,terrain,tint:Color,label:String):
	if edges.is_empty():return
	var batch:=SurfaceTool.new()
	batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	var colors:=[Color("#51483d"),Color("#8b7967"),tint,Color("#ad9673"),tint]
	var profile:=[Vector2(.092,-.13),Vector2(.089,.035),Vector2(.070,.117),Vector2(.068,.175),Vector2(.047,.208),Vector2(0,.214)]
	for edge in edges:
		var a:Vector2=edge[0]
		var b:Vector2=edge[1]
		var tangent:Vector2=(b-a).normalized()
		var inward:=Vector2(-tangent.y,tangent.x)
		var center:Vector2=(a+b)*.5+inward*.112
		var origin:=Vector3(center.x,terrain.sample(center.x,center.y),center.y)
		for j in range(6):
			var dir:=tangent.rotated(j*TAU/6.)
			var next:=tangent.rotated((j+1)*TAU/6.)
			for k in range(colors.size()):
				var lo:Vector2=profile[k]
				var hi:Vector2=profile[k+1]
				var normal:=Vector3((dir.x+next.x)*.5, (lo.x-hi.x)*.75/(hi.y-lo.y),(dir.y+next.y)*.5).normalized()
				batch.set_normal(normal)
				batch.set_color(colors[k])
				for i in ([0,1,2] if hi.x==0 else [0,1,2,0,2,3]):
					var r:=lo if i<2 else hi
					var v:=dir if i==0 or i==3 else next
					batch.add_vertex(origin+Vector3(v.x*r.x,r.y,v.y*r.x))
	batch.index()
	var mesh:=MeshInstance3D.new()
	mesh.name=label
	mesh.mesh=batch.commit()
	var mat:=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.vertex_color_is_srgb=true
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mesh.material_override=mat
	parent.add_child(mesh)
