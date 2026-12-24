extends Node
# Temporary debug helper: plays the chart perfectly and logs every player animation change.
var ui
var bf
var presses := []   # [press_time, release_time, action]
var held := {}
var prev_anim := ""
var prev_playing := true

func _ready() -> void:
	ui = get_parent()
	await get_tree().process_frame
	bf = ui.player
	for n in ui.playerNotes:
		presses.append([n[0], n[0] + max(n[1], 0.05), ui.PressedSide(n[2])])
	ui.noteHit.connect(func(s, sus): if not sus: log_line("noteHit side=%d" % s))
	ui.OnBeatHit.connect(func(b): log_line("beat %d (playerSinged=%d)" % [b, ui.playerSinged]))

func now() -> float:
	return ui.music.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()

func log_line(t: String) -> void:
	print("TEST %.3f  %s" % [now(), t])

func _process(_d: float) -> void:
	if ui == null or bf == null or not ui.music.playing:
		return
	var t := now()
	for p in presses:
		if t >= p[0] and not held.has(p) and t < p[1]:
			held[p] = true
			Input.action_press(p[2])
		elif t >= p[1] and held.get(p, false):
			held[p] = false
			Input.action_release(p[2])
	if bf.animation != prev_anim:
		log_line("ANIM %s -> %s   (playerSinged=%d)" % [prev_anim, bf.animation, ui.playerSinged])
		prev_anim = bf.animation
	if bf.is_playing() != prev_playing:
		log_line("  %s %s on frame %d" % [bf.animation, "PLAYING" if bf.is_playing() else "STOPPED", bf.frame])
		prev_playing = bf.is_playing()
	if t > 7.0:
		get_tree().quit()
