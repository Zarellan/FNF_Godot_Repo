extends Control

var target_time: float = 0.0
var scroll_speed: float = 450.0
var hit_point: Control
var direction: Vector2
var music: AudioStreamPlayer
var game: Node # the GameUI that owns scroll_speed

func setup(p_target_time: float, p_scroll_speed: float, p_hit_point: Control, p_direction: Vector2, p_music: AudioStreamPlayer) -> void:
	target_time = p_target_time
	game = get_parent() # GameUI adds the arrow as its child before calling setup
	scroll_speed = p_scroll_speed
	hit_point = p_hit_point
	direction = p_direction
	music = p_music

func _process(_delta: float) -> void:
	var song_time = music.get_playback_position() + AudioServer.get_time_since_last_mix()
	song_time -= AudioServer.get_output_latency()

	scroll_speed = game.scroll_speed # live speed, so mid-song speed changes apply right away
	var time_until_hit = target_time - song_time
	global_position = hit_point.global_position + (direction * (time_until_hit * scroll_speed))

	# Clean up after it passes the target (adjust -0.2 to your miss window)
	if time_until_hit < -0.2:
		queue_free()
