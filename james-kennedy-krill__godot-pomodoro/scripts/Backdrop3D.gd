extends Node3D

@export var rotation_speed_deg_per_sec: float = 12.0

# Hover / breath (bounce)
@export var hover_amp_work: float = 0.10       # meters peak (work)
@export var hover_amp_break: float = 0.14      # meters peak (breaks)
@export var hover_speed_work: float = 0.35     # cycles/sec
@export var hover_speed_break: float = 0.55
@export var breath_scale_amp: float = 0.02     # ±2% scale
@export var bounce_mult_work: float = 1.6
@export var bounce_mult_break: float = 1.8
@export var breath_mult: float = 1.4


# Smooth fade for bounce on start/stop/pause/resume
@export var anim_fade_in_sec: float = 0.8
@export var anim_fade_out_sec: float = 0.6

# Progress → vertical rise (adds on top of hover)
@export var rise_height_work: float = 0.25
@export var rise_height_break: float = 0.18

# Progress → emission/glow
@export var emit_min: float = 0.15
@export var emit_max: float = 0.45

# Per-state tints (kept soft)
@export var tint_work: Color = Color(0.85, 0.90, 1.00, 1.0)
@export var tint_short: Color = Color(0.80, 1.00, 0.95, 1.0)
@export var tint_long: Color = Color(0.95, 0.85, 1.00, 1.0)

@onready var focus_mesh: Node3D = $"FocusMesh"
@onready var light: DirectionalLight3D = $"DirectionalLight3D"
@onready var audio: AudioStreamPlayer = get_node_or_null("Audio")

@export var sfx_work: AudioStream
@export var sfx_short: AudioStream
@export var sfx_long: AudioStream

var _phase: float = 0.0
var _base_y: float = 0.0
var _current_total_s: int = 0
var _progress_01: float = 0.0
var _state: String = "idle"

# Bounce on/off weight (0..1), tweened for ease in/out
var _anim_weight: float = 0.0

func _ready() -> void:
	add_to_group("backdrop")
	if Engine.has_singleton("Pomodoro"):
		Pomodoro.state_changed.connect(_on_state_changed)
		Pomodoro.tick.connect(_on_tick)

	if is_instance_valid(focus_mesh):
		_base_y = focus_mesh.transform.origin.y

func _process(delta: float) -> void:
	# Gentle constant rotation (kept even when idle; remove if you want it to stop too)
	if is_instance_valid(focus_mesh):
		focus_mesh.rotate_y(deg_to_rad(rotation_speed_deg_per_sec * delta))

	# Advance phase
	var speed: float = hover_speed_work if _state == "work" else hover_speed_break
	_phase += delta * (speed * PI * 2.0)

	# Eased animation weight: hits full amplitude faster on start
	var w: float = _ease_out_cubic(_anim_weight)

	# Vertical hover (stronger while running)
	var amp_base: float = hover_amp_work if _state == "work" else hover_amp_break
	var amp_mult: float = bounce_mult_work if _state == "work" else bounce_mult_break
	var amp_cur: float = amp_base * amp_mult * w
	var hover_y: float = sin(_phase) * amp_cur

	# Progress rise (unchanged)
	var rise: float = _progress_01 * (rise_height_work if _state == "work" else rise_height_break)
	_set_focus_y(_base_y + hover_y + rise)

	# “Breath” scale, boosted and eased
	var breath_amp: float = breath_scale_amp * breath_mult * w
	var breath_cur: float = 1.0 + sin(_phase * 0.5) * breath_amp
	_set_focus_scale(breath_cur)

func _ease_out_cubic(x: float) -> float:
	var t: float = clamp(x, 0.0, 1.0)
	return 1.0 - pow(1.0 - t, 3.0)


func _on_state_changed(state: String) -> void:
	_state = state
	var t: Tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	match state:
		"work":
			_current_total_s = Pomodoro.work_minutes * 60
			_progress_01 = 0.0
			_tint_and_emit(tint_work, emit_min)
			t.tween_property(light, "light_energy", 1.0, 0.8)
			_set_animating(true)
			_chime(sfx_work)
		"short_break":
			_current_total_s = Pomodoro.short_break_minutes * 60
			_progress_01 = 0.0
			_tint_and_emit(tint_short, emit_min)
			t.tween_property(light, "light_energy", 0.7, 0.8)
			_set_animating(true)
			_chime(sfx_short)
		"long_break":
			_current_total_s = Pomodoro.long_break_minutes * 60
			_progress_01 = 0.0
			_tint_and_emit(tint_long, emit_min)
			t.tween_property(light, "light_energy", 0.55, 0.8)
			_set_animating(true)
			_chime(sfx_long)
		"paused", "idle":
			# On pause/idle, fade the bounce out
			t.tween_property(light, "light_energy", 0.6, 0.5)
			_set_animating(false)

func _on_tick(seconds_left: int) -> void:
	if _current_total_s > 0:
		var done: int = _current_total_s - max(0, seconds_left)
		_progress_01 = clamp(float(done) / float(_current_total_s), 0.0, 1.0)
		_apply_progress_visuals(_progress_01)

func _apply_progress_visuals(p: float) -> void:
	# Emission ramps up with progress
	if is_instance_valid(focus_mesh) and focus_mesh.material_override is StandardMaterial3D:
		var m: StandardMaterial3D = focus_mesh.material_override
		m.emission_enabled = true
		m.emission_energy = lerp(emit_min, emit_max, p)

func _tint_and_emit(c: Color, emit: float) -> void:
	if is_instance_valid(focus_mesh) and focus_mesh.material_override is StandardMaterial3D:
		var m: StandardMaterial3D = focus_mesh.material_override
		m.albedo_color = c.lerp(Color.WHITE, 0.2)
		m.emission_enabled = true
		m.emission = c
		m.emission_energy = emit

func _chime(stream: AudioStream) -> void:
	if audio and stream:
		audio.stream = stream
	if audio and audio.stream:
		audio.play()

func _set_focus_y(y: float) -> void:
	if is_instance_valid(focus_mesh):
		var xf: Transform3D = focus_mesh.transform
		xf.origin.y = y
		focus_mesh.transform = xf

func _set_focus_scale(s: float) -> void:
	if is_instance_valid(focus_mesh):
		focus_mesh.scale = Vector3(s, s, s)

func _set_animating(on: bool) -> void:
	var dur: float = anim_fade_in_sec if on else anim_fade_out_sec
	var target: float = 1.0 if on else 0.0
	var tw: Tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(self, "_anim_weight", target, dur)
