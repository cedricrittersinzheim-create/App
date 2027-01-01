extends SceneTree
const Worker=preload("res://worker.gd")
func _initialize():call_deferred("run")
func run():
	var g=load("res://main.tscn").instantiate()
	root.add_child(g);await process_frame
	g.set_process(false)
	var parent:=Node3D.new();g.add_child(parent)
	var begin:=Time.get_ticks_msec()
	var all:Array=[]
	for i in range(1000):
		var worker=Worker.new();parent.add_child(worker)
		worker.setup(["alpine","highland","river"][i%3],Color("#97795f"))
		worker.position=Vector3(i%50,0,i/50)
		all.append(worker)
	var actor_time:=Time.get_ticks_msec()-begin
	var models:Array=[]
	begin=Time.get_ticks_msec()
	for i in range(200):
		var b:Dictionary={"id":i+1000,"type":"farm","rot":i%6}
		var model=g.m8_buildings.instantiate(g,parent,b,g.sim,Vector3(i%20,0,i/20),Vector3(1.44,.7,1.4))
		assert(model!=null)
		models.append(model)
	var build_time:=Time.get_ticks_msec()-begin
	begin=Time.get_ticks_msec()
	# Synthetic CPU animation batch, no GPU/display measurements and no fake real
	# production. Camera culling semantics match actual carrier frame loop.
	var updates:=0
	for f in range(10):
		for a in all:
			if g.m8_visible(a.position):
				a.animate(a.position+Vector3(.01,0,0),Vector3.RIGHT,.1,1.,false)
				updates+=1
	var animate_time:=Time.get_ticks_msec()-begin
	print("M8_BUDGET_CPU: 1000 actor instances in ",actor_time," ms; 200 native asset instances in ",build_time," ms; 10 synthetic visibility-capped animation passes ",animate_time," ms, ",updates," actor updates. Headless CPU only; not 1000-settler rendered FPS or active economy.")
	parent.free()
	quit()
