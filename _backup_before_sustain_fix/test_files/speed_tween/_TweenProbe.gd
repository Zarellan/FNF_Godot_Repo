extends Node
# Temporary test helper: eases scroll_speed to 500 at 3.4s and logs how far one arrow moves per frame.
var arrow: Node = null
var last := Vector2.ZERO
var max_step_before := 0.0
var max_step_during := 0.0
var started := false
var instant_jump := 0.0
func _process(_d: float) -> void:
	var ui = get_parent()
	if not ui.music.playing:
		return
	var s: float = ui.music.get_playback_position()
	if arrow == null and s > 3.2:
		for c in ui.get_children():
			if c.has_method("setup") and c.target_time > 4.0:
				arrow = c
				last = c.global_position
				break
		return
	if arrow == null or not is_instance_valid(arrow):
		return
	if s >= 3.4 and not started:
		started = true
		ui.set_scroll_speed(500.0)
	var step: float = arrow.global_position.distance_to(last)
	last = arrow.global_position
	if not started:
		max_step_before = maxf(max_step_before, step)
	elif s < 4.0:
		max_step_during = maxf(max_step_during, step)
	if s > 4.0:
		print("TEST start speed=%d  max px/frame before=%.1f  during ease=%.1f  final speed=%d" % [300, max_step_before, max_step_during, ui.scroll_speed])
		get_tree().quit()
