extends Camera3D
class_name CameraFramer

@export var target_node: NodePath
@export_range(0.02, 0.40, 0.001) var target_height_ratio: float = 0.10  # fraction of shorter side
@export_range(0.10, 0.90, 0.001) var target_screen_y: float = 0.58      # 0=top .. 1=bottom
@export var z_min: float = 0.5
@export var z_max: float = 200.0

var _target: Node3D
var _vp: Viewport

func _ready() -> void:
	add_to_group("camera_framer")
	_vp = get_viewport()
	_vp.size_changed.connect(_on_viewport_resized)

	if target_node != NodePath():
		var n: Node = get_node_or_null(target_node)
		if n and n is Node3D:
			_target = n as Node3D

	_reframe()

func set_targets(height_ratio: float, screen_y: float, reframe_now: bool = true) -> void:
	target_height_ratio = clampf(height_ratio, 0.01, 0.90)
	target_screen_y = clampf(screen_y, 0.0, 1.0)
	if reframe_now:
		_reframe()

func _on_viewport_resized() -> void:
	_reframe()

func _reframe() -> void:
	if _target == null:
		return

	# --- viewport metrics ---
	var vr: Rect2i = _vp.get_visible_rect()
	var vp_w: float = float(vr.size.x)
	var vp_h: float = float(vr.size.y)
	var shorter: float = min(vp_w, vp_h)
	var desired_height_px: float = shorter * target_height_ratio
	var desired_center_y_px: float = vp_h * target_screen_y

	# --- mesh world height & center ---
	var aabb: AABB = _target.get_aabb()
	var c_local: Vector3 = aabb.position + (aabb.size * 0.5)
	var top_local: Vector3 = Vector3(c_local.x, aabb.position.y + aabb.size.y, c_local.z)
	var bot_local: Vector3 = Vector3(c_local.x, aabb.position.y, c_local.z)

	var c_world: Vector3 = _target.to_global(c_local)
	var top_world: Vector3 = _target.to_global(top_local)
	var bot_world: Vector3 = _target.to_global(bot_local)
	var mesh_h_world: float = top_world.distance_to(bot_world)
	if mesh_h_world <= 0.0:
		return

	# --- camera optics (vertical FOV) ---
	var fov_rad: float = deg_to_rad(fov)  # Camera3D.fov is vertical in Godot 4
	var s: float = vp_h / (2.0 * tan(fov_rad * 0.5))  # screen scale factor

	# Desired distance so projected height matches: desired_h_px = s * H / z  =>  z = s * H / desired_h_px
	var z: float = (s * mesh_h_world) / max(1.0, desired_height_px)
	z = clampf(z, z_min, z_max)

	# Desired camera-space Y for the target center from pixel Y:
	# y_px = vp_h*0.5 - s * (y_cam / z)  =>  y_cam = (vp_h*0.5 - y_px) * (z / s)
	var y_cam: float = (vp_h * 0.5 - desired_center_y_px) * (z / s)

	# --- place camera without changing orientation ---
	var t: Transform3D = global_transform
	var forward: Vector3 = -t.basis.z
	var up: Vector3 = t.basis.y
	var new_pos: Vector3 = c_world - forward * z + up * (-y_cam)

	t.origin = new_pos
	global_transform = t
