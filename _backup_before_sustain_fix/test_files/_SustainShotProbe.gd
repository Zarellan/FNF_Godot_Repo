extends Node
# Temporary test helper: saves the screen every few frames while sustains are on screen.
var frame := 0
var saved := 0
func _process(_d: float) -> void:
	var ui = get_parent()
	if not ui.music.playing:
		return
	var s: float = ui.music.get_playback_position()
	frame += 1
	if s > 1.5 and s < 5.3 and frame % 3 == 0 and saved < 60:
		var img: Image = get_viewport().get_texture().get_image()
		img.save_png("res://_sustain_test_shots/shot_%03d.png" % saved)
		saved += 1
	if s > 5.4:
		print("TEST shots saved: ", saved)
		get_tree().quit()
