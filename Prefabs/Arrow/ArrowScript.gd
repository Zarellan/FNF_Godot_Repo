extends Control
class_name Arrow
#@export var texture:TextureRect
var gameHandler:GameUIScript
var target_time: float = 0.0
var scroll_speed: float = 450.0
var hit_point: Control
var direction: Vector2
var music: AudioStreamPlayer
var noteSide:GameUIScript.NoteSideEn
var note:NoteHolder
var arrowMissed:bool = false
func setup(p_target_time: float, p_scroll_speed: float, p_hit_point: Control, p_direction: Vector2, p_music: AudioStreamPlayer, p_noteSide:GameUIScript.NoteSideEn,p_note:NoteHolder) -> void:
	target_time = p_target_time
	gameHandler = get_tree().get_first_node_in_group("GameHandler")
	scroll_speed = p_scroll_speed
	hit_point = p_hit_point
	direction = p_direction
	music = p_music
	noteSide = p_noteSide
	note = p_note
	#texture.texture = note.tex
	var song_time = music.get_playback_position() + AudioServer.get_time_since_last_mix()
	song_time -= AudioServer.get_output_latency()
	var time_until_hit = target_time - song_time
	global_position = hit_point.global_position + (direction * (time_until_hit * scroll_speed))
func _process(_delta: float) -> void:
	var song_time = music.get_playback_position() + AudioServer.get_time_since_last_mix()
	song_time -= AudioServer.get_output_latency()

	scroll_speed = gameHandler.scroll_speed # live speed, so mid-song speed changes apply right away
	var time_until_hit = target_time - song_time
	global_position = GameUIScript.center_of(hit_point) + (direction * (time_until_hit * scroll_speed))
	
	if (noteSide < 4):
		if time_until_hit < 0:
			gameHandler.noteHitOpponent.emit(noteSide,false)
			queue_free()
	else:
		if time_until_hit < -0.2 && !arrowMissed:
			gameHandler.noteMiss.emit(noteSide,false)
			arrowMissed = true
	#	if Input.is_action_just_pressed(GameUIScript.PressedSide(noteSide)) && global_position.distance_to(GameUIScript.center_of(hit_point)) < gameHandler.scroll_speed * 0.166:
	#		gameHandler.noteHit.emit(noteSide)
	#		queue_free()
	#	if time_until_hit < -0.2:
	#		queue_free()
	
