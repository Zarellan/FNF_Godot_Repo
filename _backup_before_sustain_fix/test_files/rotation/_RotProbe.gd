extends Node
# Temporary test helper: saves screenshots while sustains are on screen, then quits.
@export var prefix: String = "diag"
var frame := 0
var saved := 0
func _process(_d: float) -> void:
	var ui = get_parent()
	if not ui.music.playing:
		return
	var s: float = ui.music.get_playback_position()
	frame += 1
	if s > 2.0 and s < 5.2 and frame % 4 == 0 and saved < 40:
		get_viewport().get_texture().get_image().save_png("res://_rot_test_shots/%s_%03d.png" % [prefix, saved])
		saved += 1
	if s > 5.3:
		print("TEST %s shots: %d" % [prefix, saved])
		get_tree().quit()
