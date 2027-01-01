extends RefCounted
# Logical axial q,r. Unit neighbor distance, pointy-top regular hexes.
const DIRS=[Vector2i(1,0),Vector2i(0,1),Vector2i(-1,1),Vector2i(-1,0),Vector2i(0,-1),Vector2i(1,-1)]
const SQRT3:=1.7320508075688772
const RADIUS:=0.5773502691896258
const CORNER_KEYS=[Vector2i(1,1),Vector2i(0,2),Vector2i(-1,1),Vector2i(-1,-1),Vector2i(0,-2),Vector2i(1,-1)]
static func world(p:Vector2i)->Vector2:
	return Vector2(p.x+p.y*.5,p.y*SQRT3*.5)
static func fractional(p:Vector2)->Vector2:
	var r:=p.y*2./SQRT3
	return Vector2(p.x-r*.5,r)
static func cell(p:Vector2)->Vector2i:
	var f:=fractional(p)
	var q:=roundi(f.x)
	var r:=roundi(f.y)
	var z:=roundi(-f.x-f.y)
	var dq:=absf(q-f.x)
	var dr:=absf(r-f.y)
	var dz:=absf(z+f.x+f.y)
	if dq>dr and dq>dz:q=-r-z
	elif dr>dz:r=-q-z
	return Vector2i(q,r)
static func distance(a:Vector2i,b:Vector2i)->int:
	var d:=a-b
	return maxi(maxi(absi(d.x),absi(d.y)),absi(d.x+d.y))
static func rotate(p:Vector2i,count:int)->Vector2i:
	var q:=p
	for i in range(posmod(count,6)):q=Vector2i(-q.y,q.x+q.y)
	return q
static func corner_key(p:Vector2i,i:int)->Vector2i:
	return Vector2i(2*p.x+p.y,3*p.y)+CORNER_KEYS[posmod(i,6)]
static func corner_world(p:Vector2i,i:int)->Vector2:
	var k:=corner_key(p,i)
	return Vector2(k.x*.5,k.y*SQRT3/6.)
static func range_cells(center:Vector2i,radius:int)->Array[Vector2i]:
	var out:Array[Vector2i]=[]
	for q in range(-radius,radius+1):
		for r in range(maxi(-radius,-radius-q),mini(radius,radius-q)+1):
			out.append(center+Vector2i(q,r))
	return out
