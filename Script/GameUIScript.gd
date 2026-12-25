extends Control
class_name GameUIScript

var gameHealth:float = 1.0
var gameHealthMax:float = 2.0

var bpm:float = 160
var crochet:float = 0
@export var arrow_scene: PackedScene
@export var hold_note_scene: PackedScene # Your ProgressBar .tscn
@export var healthbar:ProgressBar
@export var scroll_speed: float = 450.0
@export var sustain_power: float = 0.80 # Matches your ForgivenSustainLevel (0.4, 0.7, 0.8, 1.0, 1.3)
@export var sustain_width: float = 40.0 # Width of the tail (arrow is 40 wide)


@export var sustain_piece_height: float = 0.0
@export var sustain_color: Color = Color(0.8, 0.8, 0.8, 1.0) # Used when a texture below is empty
@export var sustain_middle_texture: Texture2D # Every piece except the last
@export var sustain_end_texture: Texture2D # The last piece (a short sustain is only this)
@export_file("*.mid") var chart_path: String = "" # MIDI chart. Empty = use the notes list below
@export var midi_min_hold: float = 0.15 # MIDI notes shorter than this (seconds) are taps

@onready var music: AudioStreamPlayer = $AudioStreamPlayer
#@export var noteSideControl:Array[NoteSide]
@export var noteSideHolder:Array[NoteHolder]

signal noteHit(side:NoteSideEn,isSustain:bool)
signal noteMiss(side:NoteSideEn,isSustain:bool)
signal noteHitOpponent(side:NoteSideEn,isSustain:bool)

signal OnBeatHit(curBeat:int)
enum NoteSideEn {
	OLeft,
	ORight,
	OUp,
	ODown,
	PLeft,
	PRight,
	PUp,
	PDown,
}

var playerNotes: Array = [
	[2.0, 0.2,NoteSideEn.PLeft],
	[2.0, 0.2,NoteSideEn.PUp],
	[2.5, 0.0,NoteSideEn.PLeft],
	[3.0, 0.75,NoteSideEn.PDown],
	[4.0, 0.0,NoteSideEn.PLeft],
	[4.25, 1.0,NoteSideEn.PRight]
]
var OpponentNotes: Array = [
	[1.0, 0.2,NoteSideEn.OLeft],
]
var next_note_index: int = 0
var next_note_index_opponent:int = 0
var speed_tween: Tween # the speed change in progress, if any


static func PressedSide(side:NoteSideEn):
	match (side):
		NoteSideEn.PLeft:
			return "PressLeft"
		NoteSideEn.PDown:
			return "PressDown"
		NoteSideEn.PUp:
			return "PressUp"
		NoteSideEn.PRight:
			return "PressRight"
static func center_of(c: Control) -> Vector2:
	return c.get_global_transform() * (c.size * 0.5)

var player:Node2D
func _ready() -> void:
	SetHealth(0)
	player = get_tree().get_first_node_in_group("player")
	if (!is_instance_valid(player)):
		push_error("warning: no player found in the scene")
	#if chart_path != "":
	#	playerNotes = MidiParser.load_side(chart_path,true, [],0.14)
	#	$AudioStreamPlayer.play(12)
	pass

func ChooseSideNote(side:NoteSideEn):
	match (side):
		NoteSideEn.PLeft:
			return noteSideHolder[0]
		NoteSideEn.PDown:
			return noteSideHolder[1]
		NoteSideEn.PUp:
			return noteSideHolder[2]
		NoteSideEn.PRight:
			return noteSideHolder[3]
		NoteSideEn.OLeft:
			return noteSideHolder[4]
		NoteSideEn.ODown:
			return noteSideHolder[5]
		NoteSideEn.OUp:
			return noteSideHolder[6]
		NoteSideEn.ORight:
			return noteSideHolder[7]
		_:
			push_error("no side found as %s" % side)

func StartSide(side:NoteHolder):
	return side.start
func EndSide(side:NoteHolder):
	return side.end

func spawn_note(p_target_time: float, p_hold_length: float = 0.0, side:NoteSideEn = NoteSideEn.PLeft) -> void:
	var dir = center_of(EndSide(ChooseSideNote(side))).direction_to(center_of(StartSide(ChooseSideNote(side))))

	# 1. Spawn HEAD note
	var new_arrow = arrow_scene.instantiate()
	add_child(new_arrow)
	new_arrow.setup(p_target_time, scroll_speed, EndSide(ChooseSideNote(side)), dir, music, side, ChooseSideNote(side))

	# 2. Spawn SUSTAIN pieces
	if p_hold_length > 0.0:
		_spawn_sustain(p_target_time, p_hold_length, dir, side)

func _natural_height(tex: Texture2D) -> float:
	if tex == null:
		return 0.0
	var tex_size: Vector2 = tex.get_size()
	if tex_size.x <= 0.0:
		return 0.0
	return tex_size.y * (sustain_width / tex_size.x)

func _spawn_sustain(p_target_time: float, p_hold_length: float, dir: Vector2, side:NoteSideEn) -> void:
	var total_time: float = p_hold_length * sustain_power
	if total_time <= 0.0 or scroll_speed <= 0.0:
		return
	var total_px: float = total_time * scroll_speed
	var holder: NoteHolder = ChooseSideNote(side)
	var frames := SparrowSprite.load_atlas("res://Sprite/NOTE_assets")
	var middle_tex: Texture2D = frames.get(holder.noteColorHoldPiece + "0000", sustain_middle_texture)
	var end_tex: Texture2D = frames.get(holder.noteColorHoldEnd + "0000", sustain_end_texture)

	var piece_px: float = sustain_piece_height
	if piece_px <= 0.0:
		piece_px = _natural_height(middle_tex)
	if piece_px <= 0.0:
		piece_px = 40.0

	var cap_px: float = _natural_height(end_tex)
	if cap_px <= 0.0:
		cap_px = piece_px

	# Each entry: [start_px, end_px, texture_from, texture_to, is_end]
	# texture_from / texture_to = which part of the texture (0 = top, 1 = bottom) the piece shows
	var pieces: Array = []
	if total_px <= cap_px:
		pieces.append([0.0, total_px, 1.0 - total_px / cap_px, 1.0, true])
	else:
		var body_px: float = total_px - cap_px
		# Ignore a leftover under 1% of a piece (float noise) instead of
		# making an extra, almost invisible piece
		var count: int = maxi(1, ceili(body_px / piece_px - 0.01))
		for i in range(count):
			var a: float = i * piece_px
			var b: float = body_px if i == count - 1 else (i + 1) * piece_px
			pieces.append([a, b, 0.0, minf(1.0, (b - a) / piece_px), false])
		pieces.append([body_px, total_px, 0.0, 1.0, true])

	for p in pieces:
		var piece = hold_note_scene.instantiate()
		add_child(piece)
		piece.setup_piece(
			p_target_time + p[0] / scroll_speed, # start time
			p_target_time + p[1] / scroll_speed, # end time
			scroll_speed,
			EndSide(ChooseSideNote(side)),
			dir,
			music,
			sustain_width,
			sustain_color,
			p[4], # is_last
			middle_tex,
			end_tex,
			p[2],
			p[3],
			side
		)

var holdTimer:float = 0
var singDuration:float = 4
func playerIdleHandle(delta):
	
	if player.animation == "left" \
		|| player.animation == "right"\
		|| player.animation == "up" \
		|| player.animation == "down":
		holdTimer += delta
		
	var keyHold = false
	for i in range(4,8,1):
		if Input.is_action_pressed(PressedSide(i)):
			keyHold = true
			break
	if !keyHold && holdTimer >= (crochet / 4.0) * singDuration:
		player.PlayAnimation("idle")
		holdTimer = 0

func _process(delta: float) -> void:
	if !is_instance_valid(music) || !music.playing:
		return
	if Input.is_action_just_pressed("ui_down"):
		TweenUtils.tweenCustom(self,scroll_speed,1200,0.2,TweenUtils.Ease.InOutSine,func(val):
			scroll_speed = val)
	var song_time = music.get_playback_position() + AudioServer.get_time_since_last_mix()
	song_time -= AudioServer.get_output_latency()
	PlayPerBeat(song_time)
	crochet = 60.0 / bpm
	if (is_instance_valid(player)):
		playerIdleHandle(delta)
	while next_note_index_opponent < OpponentNotes.size():
		var side: NoteSideEn = OpponentNotes[next_note_index_opponent][2]
		var distance = center_of(StartSide(ChooseSideNote(side))).distance_to(center_of(EndSide(ChooseSideNote(side))))
		var spawn_lead_time = distance / scroll_speed
		var note_time: float = OpponentNotes[next_note_index_opponent][0]
		var hold_length: float = OpponentNotes[next_note_index_opponent][1]
		if song_time >= note_time - spawn_lead_time:
			spawn_note(note_time, hold_length,side)
			next_note_index_opponent += 1
		else:
			break

	while next_note_index < playerNotes.size():
		var side: NoteSideEn = playerNotes[next_note_index][2]
		var distance = center_of(StartSide(ChooseSideNote(side))).distance_to(center_of(EndSide(ChooseSideNote(side))))
		var spawn_lead_time = distance / scroll_speed
		var note_time: float = playerNotes[next_note_index][0]
		var hold_length: float = playerNotes[next_note_index][1]
		if song_time >= note_time - spawn_lead_time:
			spawn_note(note_time, hold_length,side)
			next_note_index += 1
		else:
			break

	for side in [NoteSideEn.PLeft, NoteSideEn.PRight, NoteSideEn.PUp, NoteSideEn.PDown]:
		if Input.is_action_just_pressed(PressedSide(side)):
			hit_earliest(side, song_time)

func hit_earliest(side: NoteSideEn, song_time: float) -> void:
	var best = null
	for child in get_children():
		if child.has_method("setup") and child.noteSide == side and not child.is_queued_for_deletion():
			if absf(child.target_time - song_time) < 0.166:
				if best == null or child.target_time < best.target_time:
					best = child
	if best && !best.arrowMissed:
		noteHit.emit(side, false)
		best.queue_free()

var pendNote = []

func _on_note_hit(side: GameUIScript.NoteSideEn,isSustain:bool) -> void:
	if pendNote.is_empty() && is_instance_valid(player):
		PlayNoteNow.call_deferred()
	
	if !isSustain:
		SetHealthPerSec(1.2)
	else:
		SetHealthPerSec(0.2)
	pendNote.append(side)
	holdTimer = 0.0
	pass # Replace with function body.

func _on_note_miss(side: GameUIScript.NoteSideEn,isSustain:bool) -> void:
	SetHealthPerSec(-2)
	holdTimer = 0.0
	pass # Replace with function body.

func SetHealthPerSec(rate: float) -> void:
	SetHealth(rate * get_process_delta_time())
func SetHealth(inc:float):
	gameHealth = clampf(gameHealth+(inc),0,gameHealthMax)
	healthbar.value = gameHealth

func bar_edge_position(bar: ProgressBar) -> Vector2: # this one matters to avoid bugs and fit's the icon in correct value position (thanks AI for this function method advice)
	var ratio := (bar.value - bar.min_value) / (bar.max_value - bar.min_value)
	var x := bar.size.x * ratio
	if bar.fill_mode == ProgressBar.FILL_END_TO_BEGIN:
		x = bar.size.x - x
	return bar.get_global_transform() * Vector2(x, bar.size.y * 0.5)
func PlayNoteNow():
	if NoteSideEn.PLeft in pendNote:
		player.PlayAnimation("left")
	elif NoteSideEn.PDown in pendNote:
		player.PlayAnimation("down")
	elif NoteSideEn.PUp in pendNote:
		player.PlayAnimation("up")
	elif NoteSideEn.PRight in pendNote:
		player.PlayAnimation("right")
	pendNote.clear()


func _on_note_hit_opponent(side: GameUIScript.NoteSideEn,isSustain:bool) -> void:
	pass # Replace with function body.

var lastBeat:int = -1
func PlayPerBeat(song_time: float):
	var beat = floori(song_time * bpm/60)
	if lastBeat != beat:
		OnBeatHit.emit(beat)
		lastBeat = beat

#var playerSinged = 0
#var beatStartPlayerIdle = 0
func _on_on_beat_hit(curBeat: int) -> void:
	#if beatStartPlayerIdle % 2 == 0 && playerSinged > 0:
	#	playerSinged -= 1
	#	if playerSinged == 0 && !player.specialAnim:
	#		player.PlayAnimation("idle")
	#beatStartPlayerIdle += 1
	#if curBeat % 4 == 0:
	#	scale = Vector2(1.1,1.1)
	#	TweenUtils.tweenScale(self,Vector2.ONE,0.8,TweenUtils.Ease.OutCirc)
	pass # Replace with function body.
