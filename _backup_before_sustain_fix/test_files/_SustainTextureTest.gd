extends Node
# Temporary test helper: prints how many sustain pieces exist at a few song times.
var reported := {}
func _process(_d: float) -> void:
	var ui = get_parent()
	if not ui.music.playing:
		return
	var s: float = ui.music.get_playback_position()
	for mark in [1.5, 2.0, 3.0, 3.4, 3.7, 4.5, 5.0, 5.5, 6.0]:
		if s >= mark and not reported.has(mark):
			reported[mark] = true
			var n := 0
			for c in ui.get_children():
				if c.has_method("setup_piece"):
					n += 1
			print("TEST t=%.2f sustain_pieces=%d" % [s, n])
