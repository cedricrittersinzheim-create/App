extends SceneTree
const Pose=preload("res://craft_pose.gd")
func _initialize():call_deferred("run")
func run():
	var worker=preload("res://worker.gd").new()
	root.add_child(worker)
	worker.setup("river",Color.WHITE)
	var catalogues=JSON.parse_string(FileAccess.get_file_as_string("res://catalogue.json"))
	var roles:Dictionary={}
	for realm in catalogues.values():
		for role in realm:
			if not realm[role].enabled or realm[role].get("profession","")=="":continue
			roles[role]=true
			if role in ["wood","forester","quarry"]:continue
			assert(Pose.PROFILES.has(role))
			Pose.pose(worker,role,.12)
			var before=worker.arms[1].rotation.x
			Pose.pose(worker,role,.51)
			assert(is_finite(worker.arms[1].rotation.x) and not is_equal_approx(before,worker.arms[1].rotation.x))
	print("ROLES_PASS ",roles.size()," professions")
	quit()
