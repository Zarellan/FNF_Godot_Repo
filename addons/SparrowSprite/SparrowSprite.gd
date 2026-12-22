class_name SparrowSprite
extends AnimatedSprite2D
## Plays animations from an FNF-style atlas: a PNG and a Sparrow XML with the same name.
##
## Set atlas_path (no extension) and fill "anims" with  animation name -> XML prefix,
## then call play_anim("idle", true) or play_anim("left").
## SparrowSprite.load_atlas(path) also works on its own and returns
## { "frame name0000": AtlasTexture } for single images (like sustain pieces).

@export var atlas_path: String = "res://Sprite/BOYFRIEND" ## PNG + XML path, without the extension
@export var anims: Dictionary[String, String] = {"idle": "BF idle dance"} ## animation name -> XML prefix
@export var anim_offsets: Dictionary[String, Vector2] = {} ## in pixels (FNF/Psych offsets: flip the sign)
@export var fps: float = 24.0

static var _atlas_cache: Dictionary = {} # atlas path -> frames, so each atlas is read only once


func _ready() -> void:
	#centered = false # FNF positions and offsets are measured from the top-left corner
	var frames := load_atlas(atlas_path)
	var names := frames.keys()
	names.sort() # "...0000", "...0001", ... in order

	sprite_frames = SpriteFrames.new()
	for anim: String in anims:
		if not sprite_frames.has_animation(anim):
			sprite_frames.add_animation(anim)
		sprite_frames.set_animation_speed(anim, fps)
		var prefix: String = anims[anim]
		for frame_name: String in names:
			# "BF NOTE LEFT0003" belongs to "BF NOTE LEFT", "BF NOTE LEFT MISS0003" doesn't
			if frame_name.begins_with(prefix) and frame_name.substr(prefix.length(), 1).is_valid_int():
				sprite_frames.add_frame(anim, frames[frame_name])
		if sprite_frames.get_frame_count(anim) == 0:
			push_warning("SparrowSprite: no frames for '%s' (prefix '%s')" % [anim, prefix])


## Plays an animation from its first frame, even if it's already playing (like a repeated note).
func play_anim(anim: String, loop: bool = false) -> void:
	if not sprite_frames.has_animation(anim):
		push_warning("SparrowSprite: no animation '%s'" % anim)
		return
	sprite_frames.set_animation_loop(anim, loop)
	offset = anim_offsets.get(anim, Vector2.ZERO)
	stop()
	play(anim)


## Reads "<path>.png" + "<path>.xml" into { frame name: AtlasTexture }. Cached per path.
static func load_atlas(path: String) -> Dictionary:
	if _atlas_cache.has(path):
		return _atlas_cache[path]

	var texture: Texture2D
	if ResourceLoader.exists(path + ".png"):
		texture = load(path + ".png") # imported by Godot (inside the project)
	else:
		var image := Image.load_from_file(path + ".png") # not imported, e.g. a mod folder
		if image:
			texture = ImageTexture.create_from_image(image)
	var xml := XMLParser.new()
	if texture == null or xml.open(path + ".xml") != OK:
		push_error("SparrowSprite: can't load atlas '%s'" % path)
		return {}

	# Reads a number attribute, or gives "fallback" when it's missing
	var num := func(attr: String, fallback: float) -> float:
		var value := xml.get_named_attribute_value_safe(attr)
		return value.to_float() if value != "" else fallback

	var frames := {}
	while xml.read() == OK:
		if xml.get_node_type() != XMLParser.NODE_ELEMENT or xml.get_node_name() != "SubTexture":
			continue
		var w: float = num.call("width", 0.0)
		var h: float = num.call("height", 0.0)
		var frame := AtlasTexture.new()
		frame.atlas = texture
		frame.region = Rect2(num.call("x", 0.0), num.call("y", 0.0), w, h)
		# frameX / frameY: where the trimmed image sits inside its full-size frame
		var fx: float = num.call("frameX", 0.0)
		var fy: float = num.call("frameY", 0.0)
		frame.margin = Rect2(-fx, -fy, num.call("frameWidth", w) - w, num.call("frameHeight", h) - h)
		frames[xml.get_named_attribute_value_safe("name")] = frame

	_atlas_cache[path] = frames
	return frames
