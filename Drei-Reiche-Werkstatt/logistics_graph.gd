extends RefCounted
const Hex=preload("res://hex_grid.gd")
var adjacency:Dictionary={}
var cache:Dictionary={}
var revision:=0
var hits:=0
var searches:=0

func reset():
	adjacency.clear()
	cache.clear()
	revision=0
	hits=0
	searches=0

func invalidate():
	revision+=1
	cache.clear()

func add_edge(index:int,r:Dictionary):
	for p in [r.a,r.b]:
		if not adjacency.has(p):adjacency[p]=[]
		adjacency[p].append(index)
	invalidate()

func rebuild(roads:Array):
	adjacency.clear()
	for i in range(roads.size()):
		var r:Dictionary=roads[i]
		for p in [r.a,r.b]:
			if not adjacency.has(p):adjacency[p]=[]
			adjacency[p].append(i)
	invalidate()

func push(heap:Array,item:Array):
	heap.append(item)
	var i:int=heap.size()-1
	while i>0:
		var parent:int=(i-1)/2
		if not less(heap[i],heap[parent]):break
		var tmp:Variant=heap[parent]
		heap[parent]=heap[i];heap[i]=tmp;i=parent

func less(a:Array,b:Array)->bool:
	return a[0]<b[0] or (is_equal_approx(a[0],b[0]) and a[1]<b[1])

func pop(heap:Array)->Array:
	var result:Array=heap[0]
	var last:Variant=heap.pop_back()
	if heap.is_empty():return result
	heap[0]=last
	var i:=0
	while true:
		var l:=i*2+1
		var r:=l+1
		var best:=i
		if l<heap.size() and less(heap[l],heap[best]):best=l
		if r<heap.size() and less(heap[r],heap[best]):best=r
		if best==i:break
		var tmp:Variant=heap[i];heap[i]=heap[best];heap[best]=tmp;i=best
	return result

func path(a:Vector2i,b:Vector2i,roads:Array,cost_fn:Callable,heuristic_factor:float,limit:int)->Array:
	if a==b:return []
	var key:=Vector4i(a.x,a.y,b.x,b.y)
	if cache.has(key):
		hits+=1
		return cache[key].duplicate()
	searches+=1
	var heap:Array=[]
	var serial:=0
	var g:Dictionary={a:0.}
	var parent:Dictionary={}
	push(heap,[Hex.distance(a,b)*heuristic_factor,serial,a,0.])
	var result:Array=[]
	while not heap.is_empty():
		var item:=pop(heap)
		var p:Vector2i=item[2]
		var current:float=item[3]
		if current>float(g[p])+.000001:continue
		if p==b:
			var node:=b
			while node!=a:
				var entry:Array=parent[node]
				result.push_front(entry[1]);node=entry[0]
			break
		for e in adjacency.get(p,[]):
			var r:Dictionary=roads[e]
			var other:Vector2i=r.b if r.a==p else r.a
			var total:float=current+float(cost_fn.call(r))
			if total+0.000001>=float(g.get(other,INF)):continue
			g[other]=total
			parent[other]=[p,e]
			serial+=1
			push(heap,[total+Hex.distance(other,b)*heuristic_factor,serial,other,total])
	if cache.size()>=limit:cache.clear()
	cache[key]=result.duplicate()
	return result
