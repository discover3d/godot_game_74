extends Node

signal tick(seconds_left: int)
signal state_changed(state: String) # "work", "short_break", "long_break", "idle", "paused"
signal cycle_progress(completed: int, target: int)

# Defaults (can be overridden by saved settings / UI)
var work_minutes: int = 25
var short_break_minutes: int = 5
var long_break_minutes: int = 15
var cycles_per_long_break: int = 4

# Runtime
var _state: String = "idle"
var _seconds_left: int = 0
var _cycles_completed: int = 0  # completed work sessions in current set
var _timer := Timer.new()
var _paused: bool = false

const SAVE_PATH := "user://pomodoro.cfg"

func _ready() -> void:
	add_child(_timer)
	_timer.one_shot = false
	_timer.wait_time = 1.0
	_timer.timeout.connect(_on_timeout)
	_load_settings()
	process_mode = Node.PROCESS_MODE_ALWAYS  # keep ticking if unfocused (optional)

func start_work() -> void:
	_begin("work", work_minutes * 60)

func start_short_break() -> void:
	_begin("short_break", short_break_minutes * 60)

func start_long_break() -> void:
	_begin("long_break", long_break_minutes * 60)

func pause() -> void:
	if _state in ["idle"]: return
	if _paused: return
	_paused = true
	_timer.stop()
	_emit_state("paused")

func resume() -> void:
	if not _paused: return
	_paused = false
	_timer.start()
	_emit_state(_state)

func stop() -> void:
	_timer.stop()
	_state = "idle"
	_paused = false
	_seconds_left = 0
	_emit_state("idle")
	emit_signal("tick", 0)

func skip() -> void:
	if _state == "work":
		_end_work_to_break()
	elif _state in ["short_break", "long_break"]:
		start_work()

func set_settings(work_m: int, short_m: int, long_m: int, cycles_long: int) -> void:
	work_minutes = clamp(work_m, 1, 180)
	short_break_minutes = clamp(short_m, 1, 60)
	long_break_minutes = clamp(long_m, 1, 180)
	cycles_per_long_break = clamp(cycles_long, 1, 12)
	_save_settings()

func get_state() -> String:
	return _state if not _paused else "paused"

func get_seconds_left() -> int:
	return _seconds_left

func get_cycle_counts() -> Dictionary:
	return {"completed": _cycles_completed, "target": cycles_per_long_break}

func _begin(new_state: String, seconds: int) -> void:
	_state = new_state
	_paused = false
	_seconds_left = seconds
	_timer.start()
	_emit_state(_state)
	emit_signal("tick", _seconds_left)

func _on_timeout() -> void:
	if _seconds_left > 0:
		_seconds_left -= 1
		emit_signal("tick", _seconds_left)
		return
	# Transition when reaching zero
	match _state:
		"work":
			_cycles_completed += 1
			emit_signal("cycle_progress", _cycles_completed, cycles_per_long_break)
			_end_work_to_break()
		"short_break", "long_break":
			start_work()
		_:
			stop()

func _end_work_to_break() -> void:
	if _cycles_completed >= cycles_per_long_break:
		_cycles_completed = 0
		start_long_break()
	else:
		start_short_break()

func _emit_state(s: String) -> void:
	emit_signal("state_changed", s)

func _save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("settings", "work_minutes", work_minutes)
	cfg.set_value("settings", "short_break_minutes", short_break_minutes)
	cfg.set_value("settings", "long_break_minutes", long_break_minutes)
	cfg.set_value("settings", "cycles_per_long_break", cycles_per_long_break)
	cfg.save(SAVE_PATH)

func _load_settings() -> void:
	var cfg := ConfigFile.new()
	var err := cfg.load(SAVE_PATH)
	if err == OK:
		work_minutes = int(cfg.get_value("settings", "work_minutes", work_minutes))
		short_break_minutes = int(cfg.get_value("settings", "short_break_minutes", short_break_minutes))
		long_break_minutes = int(cfg.get_value("settings", "long_break_minutes", long_break_minutes))
		cycles_per_long_break = int(cfg.get_value("settings", "cycles_per_long_break", cycles_per_long_break))
