extends Control
## One piece of a hold note's tail, covering song time [start_time, end_time].
## It sits on the hit point, turned along the lane, and draws itself between
## two distances from the hit line. While the key is held, whatever reaches the
## hit line is eaten. When it isn't held, the tail slides past the hit line.

var start_time: float
var end_time: float
var speed: float
var gameHandler:GameUIScript
var hit_point: Control
var direction: Vector2
var music: AudioStreamPlayer
var width: float
var color: Color
var texture: Texture2D # middle or end texture
var tex_from: float # which part of the texture this piece shows (0 = top, 1 = bottom)
var tex_to: float

var near: float # distance (px) from the hit line to where the piece starts showing
var far: float # distance (px) from the hit line to the piece's end
var eaten: float # 0..1, how much of the piece has been eaten
var held_until: float # song time the tail has been eaten up to
var side:GameUIScript.NoteSideEn

var is_last: bool
var barMissed:bool = false
func setup_piece(p_start: float, p_end: float, p_speed: float, p_hit_point: Control,
		p_direction: Vector2, p_music: AudioStreamPlayer, p_width: float, p_color: Color,
		p_is_last: bool, p_middle_tex: Texture2D = null, p_end_tex: Texture2D = null,
		p_tex_from: float = 0.0, p_tex_to: float = 1.0, p_side:GameUIScript.NoteSideEn = GameUIScript.NoteSideEn.PLeft) -> void:
	start_time = p_start
	held_until = p_start # nothing eaten yet
	end_time = p_end
	gameHandler = get_tree().get_first_node_in_group("GameHandler")
	speed = p_speed
	hit_point = p_hit_point
	direction = p_direction
	music = p_music
	width = p_width
	color = p_color
	texture = p_end_tex if p_is_last else p_middle_tex
	tex_from = p_tex_from
	tex_to = p_tex_to
	side = p_side
	is_last = p_is_last
	z_index = -1 # behind the arrows
	mouse_filter = MOUSE_FILTER_IGNORE
	size = Vector2.ZERO # everything is drawn in _draw()
	_update()


func _process(_delta: float) -> void:
	if music and music.playing:
		_update()

var eating = false
func _update() -> void:
	var now := music.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()
	speed = gameHandler.scroll_speed # live speed, so mid-song speed changes apply right away

	# While the key is held, eat the tail up to "now"
	var at_hit_line := now >= start_time
	var piece_passed := now >= end_time
	var ate_enough := held_until >= end_time - 0.05 # bar tolerance
	if side > 3 && piece_passed && !barMissed && !ate_enough:
		gameHandler.noteMiss.emit(side,true)
		barMissed = true
	if side > 3 && (Input.is_action_pressed(GameUIScript.PressedSide(side))
		&& at_hit_line):
		gameHandler.noteHit.emit(side,true)
		held_until = maxf(held_until, clampf(now, start_time, end_time))
	if side < 4 && at_hit_line:
		gameHandler.noteHitOpponent.emit(side,true)
		held_until = maxf(held_until, clampf(now, start_time, end_time))
	# Distances along the lane, rounded to whole pixels so pieces never leave a gap
	var start_px := roundf((start_time - now) * speed)
	far = roundf((end_time - now) * speed)
	near = roundf((held_until - now) * speed) # where the uneaten part starts
	eaten = clampf((near - start_px) / (far - start_px), 0.0, 1.0) if far > start_px else 1.0

	if held_until >= end_time or far < -200.0:
		queue_free() # fully eaten, or slid 200 px past the hit line
		return

	# Sit on the hit point's center, turned so +Y points down the lane
	global_position = GameUIScript.center_of(hit_point)
	rotation = direction.angle() - PI / 2
	visible = far > near
	queue_redraw()
	

func _draw() -> void:
	var rect := Rect2(-width / 2, near, width, far - near)
	if texture == null:
		draw_rect(rect, color)
		return

	# This piece's part of the texture, minus the eaten part.
	# Stay half a pixel inside so the next sprite in the sheet doesn't bleed in.
	var h := float(texture.get_height())
	var bottom_limit := h - (0.5 if is_last else 1.5)
	var top := clampf(h * lerpf(tex_from, tex_to, eaten), 0.5, bottom_limit)
	var bottom := clampf(h * tex_to, 0.5, bottom_limit)
	if bottom > top:
		draw_texture_rect_region(texture, rect, Rect2(0, top, texture.get_width(), bottom - top))
