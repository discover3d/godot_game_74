extends Control

@onready var progress: ProgressRing = %Progress
@onready var time_label: Label = %TimeLabel
@onready var title: Label = %Title
@onready var cycle: Label = %Cycle
@onready var start_stop: Button = %StartStop
@onready var pause_resume: Button = %PauseResume
@onready var skip_btn: Button = %Skip
@onready var work_spin: SpinBox = %Work
@onready var short_spin: SpinBox = %Short
@onready var long_spin: SpinBox = %Long
@onready var cycles_spin: SpinBox = %Cycles
@onready var toast: Label = %Toast

const MESH_HEIGHT_FROM_RING: float = 0.22   # fraction of ring diameter → desired mesh screen height
const MESH_OFFSET_BELOW_RING: float = 0.12  # fraction of ring diameter the mesh center sits below ring bottom

const WARNING_SECONDS: int = 5
const WARNING_FLASH_HZ: float = 4.0              # flashes per second
const WARNING_FLASH_INTENSITY: float = 0.35      # 0..1, how strong the flash mixes toward white
const WARNING_RED: Color = Color(1.0, 0.15, 0.15, 1.0)

const STATE_COLORS: Dictionary = {
	"idle":        Color(1, 1, 1, 1),
	"paused":      Color(1, 1, 1, 1),
	"work":        Color(0.40, 0.75, 1.00, 1.0),
	"short_break": Color(0.40, 1.00, 0.80, 1.0),
	"long_break":  Color(0.85, 0.60, 1.00, 1.0)
}

var _current_total: int = 0

var _warning_active: bool = false
var _warning_time: float = 0.0
var _last_seconds_left: int = 0
var _state_color: Color = Color(1, 1, 1, 1)


func _ready() -> void:
	_setup_shortcuts()

	# Initialize from settings
	work_spin.value = Pomodoro.work_minutes
	short_spin.value = Pomodoro.short_break_minutes
	long_spin.value = Pomodoro.long_break_minutes
	cycles_spin.value = Pomodoro.cycles_per_long_break

	# Signals
	Pomodoro.tick.connect(_on_tick)
	Pomodoro.state_changed.connect(_on_state_changed)
	Pomodoro.cycle_progress.connect(_on_cycle_progress)

	# Initial UI
	_on_state_changed(Pomodoro.get_state())
	var c: Dictionary = Pomodoro.get_cycle_counts()
	cycle.text = "Cycle %d/%d" % [int(c["completed"]), int(c["target"])]
	_apply_ui_readability()
	
	_update_camera_frame()


	# Buttons
	start_stop.pressed.connect(_on_start_stop)
	pause_resume.pressed.connect(_on_pause_resume)
	skip_btn.pressed.connect(Pomodoro.skip)

	# Settings changed (no Variant inference loop)
	work_spin.value_changed.connect(_on_settings_changed)
	short_spin.value_changed.connect(_on_settings_changed)
	long_spin.value_changed.connect(_on_settings_changed)
	cycles_spin.value_changed.connect(_on_settings_changed)

func _process(delta: float) -> void:
	if _warning_active:
		_warning_time += delta
		_update_warning_color()


func _setup_shortcuts() -> void:
	_bind_key("pomo_toggle", KEY_SPACE)
	_bind_key("pomo_stop", KEY_S)
	_bind_key("pomo_skip", KEY_N)
	_bind_key("pomo_mute", KEY_M)

func _bind_key(action: String, key: Key) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, true)
	for ev: InputEvent in InputMap.action_get_events(action):
		if ev is InputEventKey and (ev as InputEventKey).physical_keycode == key:
			return
	var e: InputEventKey = InputEventKey.new()
	e.physical_keycode = key
	InputMap.action_add_event(action, e)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pomo_toggle"):
		if Pomodoro.get_state() in ["work","short_break","long_break","paused"]:
			_on_pause_resume()
		else:
			_on_start_stop()
	elif event.is_action_pressed("pomo_stop"):
		Pomodoro.stop()
	elif event.is_action_pressed("pomo_skip"):
		Pomodoro.skip()
	elif event.is_action_pressed("pomo_mute"):
		_toggle_mute()

func _apply_ui_readability() -> void:
	var outline_col: Color = Color(0, 0, 0, 0.70)
	var text_col: Color = Color(1, 1, 1, 0.96)
	var labels: Array = [title, time_label, cycle, toast]
	var i: int = 0
	while i < labels.size():
		var l: Label = labels[i]
		l.add_theme_color_override("font_color", text_col)
		l.add_theme_color_override("font_outline_color", outline_col)
		l.add_theme_constant_override("outline_size", 2 if l == time_label else 1)
		i += 1
	# Make the ring’s background a tad darker so it reads over light skies
	progress.bg_color = Color(progress.progress_color.r, progress.progress_color.g, progress.progress_color.b, 0.28)


func _on_start_stop() -> void:
	if Pomodoro.get_state() == "idle":
		Pomodoro.start_work()
	else:
		Pomodoro.stop()

func _on_pause_resume() -> void:
	if Pomodoro.get_state() == "paused":
		Pomodoro.resume()
	elif Pomodoro.get_state() != "idle":
		Pomodoro.pause()

func _on_tick(seconds_left: int) -> void:
	time_label.text = _fmt_mm_ss(seconds_left)
	if _current_total > 0:
		progress.max_value = 100.0
		var pct: float = (float(_current_total - seconds_left) / float(_current_total)) * 100.0
		progress.set_value(pct)
	
	_last_seconds_left = seconds_left

	var st: String = Pomodoro.get_state()
	var running: bool = (st == "work" or st == "short_break" or st == "long_break")

	if running and seconds_left <= WARNING_SECONDS:
		if not _warning_active:
			_warning_active = true
			_warning_time = 0.0
		_update_warning_color()
	elif _warning_active:
		# Clear warning and restore base color
		_warning_active = false
		progress.progress_color = _state_color
		progress.bg_color = Color(_state_color.r, _state_color.g, _state_color.b, 0.18)
		progress.queue_redraw()

func _update_warning_color() -> void:
	# How far into the last-5s ramp we are (0..1)
	var t: float = 0.0
	if _last_seconds_left < WARNING_SECONDS:
		t = float(WARNING_SECONDS - _last_seconds_left) / float(WARNING_SECONDS)
	if t < 0.0:
		t = 0.0
	if t > 1.0:
		t = 1.0

	# Lerp base state color toward red as we approach 0
	var base: Color = _state_color.lerp(WARNING_RED, t)

	# Flashing: mix toward white with a sine (0..1) scaled by intensity
	var phase: float = _warning_time * (PI * 2.0) * WARNING_FLASH_HZ
	var s: float = (sin(phase) * 0.5) + 0.5
	var flash_mix: float = s * WARNING_FLASH_INTENSITY

	var final_col: Color = base.lerp(Color(1, 1, 1, 1), flash_mix)
	progress.progress_color = final_col
	# Darker trail ring so the flash reads clearly
	progress.bg_color = Color(final_col.r, final_col.g, final_col.b, 0.28)
	progress.queue_redraw()


func _on_state_changed(state: String) -> void:
	match state:
		"work":
			title.text = "Focus"
			_current_total = Pomodoro.work_minutes * 60
			_toast("Focus time. You’ve got this.")
			start_stop.text = "Stop"
			pause_resume.text = "Pause"
		"short_break":
			title.text = "Short Break"
			_current_total = Pomodoro.short_break_minutes * 60
			_toast("Stretch. Breathe.")
			pause_resume.text = "Pause"
		"long_break":
			title.text = "Long Break"
			_current_total = Pomodoro.long_break_minutes * 60
			_toast("Reset and relax.")
			pause_resume.text = "Pause"
		"paused":
			_toast("Paused")
			pause_resume.text = "Resume"
		"idle":
			title.text = "Pomodoro"
			start_stop.text = "Start"
			pause_resume.text = "Pause"
			_current_total = 0
			progress.set_value(0.0)
			time_label.text = _fmt_mm_ss(Pomodoro.work_minutes * 60)

	_apply_state_visuals(state)

func _apply_state_visuals(state: String) -> void:
	var col: Color = Color(1, 1, 1, 1)
	if STATE_COLORS.has(state):
		col = STATE_COLORS[state] as Color

	_state_color = col
	_warning_active = false
	_warning_time = 0.0

	progress.progress_color = col
	progress.bg_color = Color(col.r, col.g, col.b, 0.18)
	progress.queue_redraw()


func _on_cycle_progress(done: int, target: int) -> void:
	cycle.text = "Cycle %d/%d" % [done, target]

func _on_settings_changed(_v: float) -> void:
	Pomodoro.set_settings(int(work_spin.value), int(short_spin.value),
		int(long_spin.value), int(cycles_spin.value))

func _fmt_mm_ss(s: int) -> String:
	var m: int = int(s / 60)
	var sec: int = int(s % 60)
	return "%02d:%02d" % [m, sec]

func _toast(msg: String) -> void:
	toast.text = msg
	toast.modulate.a = 1.0
	var t: Tween = create_tween()
	t.tween_property(toast, "modulate:a", 0.0, 1.6).set_delay(0.8)

func _toggle_mute() -> void:
	var b: Node = get_tree().get_first_node_in_group("backdrop")
	if b and b.has_method("toggle_mute"):
		var muted: bool = b.call("toggle_mute")
		_toast("Muted" if muted else "Sound on")

func _update_camera_frame() -> void:
	# Get viewport size
	var vp: Vector2 = get_viewport_rect().size

	# Ring rect in screen space
	var r: Rect2 = progress.get_global_rect()

	# Use the ring's diameter (it's square)
	var diameter: float = min(r.size.x, r.size.y)

	# Desired mesh on-screen height (pixels) based on ring diameter
	var desired_height_px: float = diameter * MESH_HEIGHT_FROM_RING

	# Desired mesh center Y (pixels): just below the ring
	var ring_bottom_y: float = r.position.y + r.size.y
	var desired_center_y_px: float = ring_bottom_y + (diameter * MESH_OFFSET_BELOW_RING)

	# Convert to CameraFramer inputs
	var shorter: float = min(vp.x, vp.y)
	var height_ratio: float = desired_height_px / shorter
	var screen_y: float = desired_center_y_px / vp.y

	# Send to the camera
	var cam_node: Node = get_tree().get_first_node_in_group("camera_framer")
	if cam_node and cam_node.has_method("set_targets"):
		cam_node.call("set_targets", height_ratio, screen_y, true)
