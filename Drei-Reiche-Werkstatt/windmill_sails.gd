extends Node3D
## Attach to imported MillSails node (the wheel pivot, not the complete building).
@export var angular_speed:float=.62
@export var wind_factor:float=1.
@export var running:bool=true
func _process(delta:float)->void:
	if running:rotate_object_local(get_meta("wheel_axis",Vector3.BACK),delta*angular_speed*wind_factor)
