extends Node
# Temporary test helper: fakes holding ui_accept from 3.0s to 3.3s, saves screenshots, quits.
var marks := [3.2, 3.5, 3.7]
func _process(_d: float) -> void:
	var ui = get_parent()
	if not ui.music.playing:
		return
	var s: float = ui.music.get_playback_position()
	if s >= 3.0 and s < 3.3:
		Input.action_press("ui_accept")
	else:
		Input.action_release("ui_accept")
	if marks.size() > 0 and s >= marks[0]:
		var n := 0
		for c in ui.get_children():
			if c.has_method("setup_piece"):
				n += 1
		get_viewport().get_texture().get_image().save_png("res://_hold_test_shots/t_%.1f.png" % marks[0])
		print("TEST t=%.2f pieces=%d" % [s, n])
		marks.pop_front()
	if s > 3.8:
		get_tree().quit()
