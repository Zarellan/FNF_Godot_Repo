extends Node
# Temporary test helper: checks GameUI loaded the MIDI chart and spawns from it.
var printed := false
func _process(_d: float) -> void:
	var ui = get_parent()
	if not ui.music.playing:
		return
	var s: float = ui.music.get_playback_position()
	if not printed:
		printed = true
		print("TEST notes loaded: ", ui.notes)
	if s > 4.6:
		var pieces := 0
		for c in ui.get_children():
			if c.has_method("setup_piece"):
				pieces += 1
		print("TEST at 4.6s: next_note_index=%d sustain_pieces=%d" % [ui.next_note_index, pieces])
		get_tree().quit()
