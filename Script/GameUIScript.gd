extends Control
class_name GameUIScript

@export var arrow_scene: PackedScene
@export var hold_note_scene: PackedScene # Your ProgressBar .tscn
@export var scroll_speed: float = 450.0
@export var sustain_power: float = 0.80 # Matches your ForgivenSustainLevel (0.4, 0.7, 0.8, 1.0, 1.3)
@export var sustain_width: float = 40.0 # Width of the tail (arrow is 40 wide)
## Pixel height of one middle piece. 0 = auto: the middle texture's own height
## at sustain_width (keeps its aspect ratio), or 40 px if there is no texture.
## Pieces are sized in PIXELS, so slower scroll speeds simply use fewer pieces
## instead of squashing them.
@export var sustain_piece_height: float = 0.0
@export var sustain_color: Color = Color(0.8, 0.8, 0.8, 1.0) # Used when a texture below is empty
@export var sustain_middle_texture: Texture2D # Every piece except the last
@export var sustain_end_texture: Texture2D # The last piece (a short sustain is only this)
@export_file("*.mid") var chart_path: String = "" # MIDI chart. Empty = use the notes list below
@export var midi_min_hold: float = 0.15 # MIDI notes shorter than this (seconds) are taps

@onready var music: AudioStreamPlayer = $AudioStreamPlayer
@export var noteSideControl:Array[NoteSide]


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
# [target_time, hold_length]
var playerNotes: Array = [
	[2.0, 0.2,NoteSideEn.PLeft],
	[2.5, 0.0,NoteSideEn.PLeft],
	[3.0, 0.75,NoteSideEn.PUp],
	[4.0, 0.0,NoteSideEn.PLeft],
	[4.25, 1.0,NoteSideEn.PUp]
]
var next_note_index: int = 0
var speed_tween: Tween # the speed change in progress, if any


## Change the scroll speed smoothly over "duration" seconds (0 = instantly).

static func PressedSide(side:NoteSideEn):
	match (side):
		NoteSideEn.PLeft:
			return "PressLeft"
		NoteSideEn.PUp:
			return "PressUp"
static func center_of(c: Control) -> Vector2:
	return c.get_global_transform() * (c.size * 0.5)

func _ready() -> void:
	pass
	#if chart_path != "":
	#	playerNotes = MidiParser.load_chart(chart_path, midi_min_hold)
	#	$AudioStreamPlayer.play(12)

func ChooseSideNote(side:NoteSideEn):
	match (side):
		NoteSideEn.PLeft:
			return noteSideControl[0]
		NoteSideEn.PUp:
			return noteSideControl[1]
		_:
			push_error("no side found as %s" % side)

func StartSide(side:NoteSide):
	return get_node(side.start)
func EndSide(side:NoteSide):
	return get_node(side.end)

func spawn_note(p_target_time: float, p_hold_length: float = 0.0, side:NoteSideEn = NoteSideEn.PLeft) -> void:
	var dir = center_of(EndSide(ChooseSideNote(side))).direction_to(center_of(StartSide(ChooseSideNote(side))))

	# 1. Spawn HEAD note
	var new_arrow = arrow_scene.instantiate()
	add_child(new_arrow)
	new_arrow.setup(p_target_time, scroll_speed, EndSide(ChooseSideNote(side)), dir, music, side, ChooseSideNote(side))

	# 2. Spawn SUSTAIN pieces
	if p_hold_length > 0.0:
		_spawn_sustain(p_target_time, p_hold_length, dir, side)


## Height a texture has when drawn at sustain_width without distortion.
func _natural_height(tex: Texture2D) -> float:
	if tex == null:
		return 0.0
	var tex_size: Vector2 = tex.get_size()
	if tex_size.x <= 0.0:
		return 0.0
	return tex_size.y * (sustain_width / tex_size.x)


## Splits one hold into pieces measured in pixels:
##   [middle][middle]...[last middle, cropped to fit][end cap]
## - Every middle piece is exactly piece_px tall (never squashed or stretched).
## - The last middle piece is CROPPED to whatever space is left.
## - The end cap keeps its own natural height at the very end of the tail.
## - If the whole sustain is shorter than the end cap, there is only the end
##   cap, cropped from the top (so you still see its rounded bottom).
func _spawn_sustain(p_target_time: float, p_hold_length: float, dir: Vector2, side:NoteSideEn) -> void:
	var total_time: float = p_hold_length * sustain_power
	if total_time <= 0.0 or scroll_speed <= 0.0:
		return
	var total_px: float = total_time * scroll_speed

	var piece_px: float = sustain_piece_height
	if piece_px <= 0.0:
		piece_px = _natural_height(sustain_middle_texture)
	if piece_px <= 0.0:
		piece_px = 40.0

	var cap_px: float = _natural_height(sustain_end_texture)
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
			sustain_middle_texture,
			sustain_end_texture,
			p[2],
			p[3],
			side
		)


func _process(_delta: float) -> void:
	if not music.playing:
		return
	
	if Input.is_action_just_pressed("ui_down"):
		TweenUtils.tweenCustom(self,scroll_speed,1200,0.2,TweenUtils.Ease.InOutSine,func(val):
			scroll_speed = val)
	var song_time = music.get_playback_position() + AudioServer.get_time_since_last_mix()
	song_time -= AudioServer.get_output_latency()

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
