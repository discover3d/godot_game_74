extends Control
class_name ProgressRing

@export var max_value: float = 100.0
@export var ring_thickness: float = 16.0
@export var bg_color: Color = Color(1, 1, 1, 0.18)
@export var progress_color: Color = Color(1, 1, 1, 1)
@export var start_angle_deg: float = -90.0  # start at top

var _value: float = 0.0

# Keep API compatibility with progress.set_value(pct)
func set_value(v: float) -> void:
	_value = clampf(v, 0.0, max_value)
	queue_redraw()

const TAU_F: float = PI * 2.0

func _draw() -> void:
	var rect: Rect2 = get_rect()
	var center: Vector2 = rect.size * 0.5
	var radius: float = min(rect.size.x, rect.size.y) * 0.5 - ring_thickness * 0.5
	if radius <= 0.0 or max_value <= 0.0:
		return

	# Background ring
	draw_arc(center, radius, 0.0, TAU_F, 180, bg_color, ring_thickness, true)

	# Progress arc
	var ratio: float = _value / max_value
	if ratio <= 0.0:
		return
	var from_angle: float = deg_to_rad(start_angle_deg)
	var to_angle: float = from_angle + TAU_F * ratio
	var points: int = max(12, int(180.0 * ratio))
	draw_arc(center, radius, from_angle, to_angle, points, progress_color, ring_thickness, true)
