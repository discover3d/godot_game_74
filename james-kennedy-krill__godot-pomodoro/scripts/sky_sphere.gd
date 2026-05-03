extends MeshInstance3D
@export var target_radius: float = 500.0
func _ready() -> void:
	var r: float = 1.0
	if mesh is SphereMesh:
		r = max(0.001, (mesh as SphereMesh).radius)
	var s: float = target_radius / r
	scale = Vector3(s, s, s)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
