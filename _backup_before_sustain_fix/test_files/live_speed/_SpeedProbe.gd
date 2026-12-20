extends Node
# Temporary test helper: doubles scroll_speed at 3.4s, saves screenshots before/after, quits.
var marks := [3.35, 3.45, 3.8]
func _process(_d: float) -> void:
	var ui = get_parent()
	if not ui.music.playing:
		return
	var s: float = ui.music.get_playback_position()
	if s >= 3.4:
		ui.scroll_speed = 400.0
	if marks.size() > 0 and s >= marks[0]:
		get_viewport().get_texture().get_image().save_png("res://_speed_test_shots/t_%.2f.png" % marks[0])
		print("TEST t=%.2f speed=%d" % [s, ui.scroll_speed])
		marks.pop_front()
	if s > 3.9:
		get_tree().quit()
