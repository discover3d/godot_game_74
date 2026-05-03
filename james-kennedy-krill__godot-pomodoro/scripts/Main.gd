extends Node

@export var pause_on_unfocus: bool = true
var _was_running: bool = false

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT:
			if pause_on_unfocus:
				var st: String = Pomodoro.get_state()
				if st == "work" or st == "short_break" or st == "long_break":
					_was_running = true
					Pomodoro.pause()
				else:
					_was_running = false

		NOTIFICATION_APPLICATION_FOCUS_IN:
			if pause_on_unfocus and _was_running and Pomodoro.get_state() == "paused":
				Pomodoro.resume()

		NOTIFICATION_APPLICATION_PAUSED:
			# (e.g., minimized or OS pauses the app)
			if pause_on_unfocus:
				var st2: String = Pomodoro.get_state()
				if st2 == "work" or st2 == "short_break" or st2 == "long_break":
					_was_running = true
					Pomodoro.pause()
				else:
					_was_running = false

		NOTIFICATION_APPLICATION_RESUMED:
			if pause_on_unfocus and _was_running and Pomodoro.get_state() == "paused":
				Pomodoro.resume()
