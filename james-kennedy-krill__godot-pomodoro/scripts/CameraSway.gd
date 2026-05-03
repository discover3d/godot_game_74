extends Camera3D

@export var sway_amp: Vector2 = Vector2(0.03, 0.02) # radians
@export var sway_speed: Vector2 = Vector2(0.07, 0.05)

var _t := 0.0
var _basis0: Basis

func _ready() -> void:
	_basis0 = global_transform.basis

func _process(delta: float) -> void:
	_t += delta
	var yaw = sin(_t * sway_speed.x) * sway_amp.x
	var pitch = cos(_t * sway_speed.y) * sway_amp.y
	var rot := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
	global_transform.basis = rot * _basis0
