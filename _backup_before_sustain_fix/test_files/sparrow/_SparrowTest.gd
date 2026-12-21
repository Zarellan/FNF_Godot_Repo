extends Node
# Temporary test helper for SparrowSprite.
const SS = preload("res://addons/SparrowSprite/SparrowSprite.gd")
var s
var t := 0.0
func _ready() -> void:
	s = SS.new()
	s.atlas_path = "res://_sparrow_test/test"
	s.anims.assign({"idle": "TEST idle", "miss": "TEST idle MISS"})
	s.anim_offsets.assign({"miss": Vector2(10, 20)})
	s.fps = 24.0
	add_child(s)
	print("TEST idle frames=%d miss frames=%d" % [s.sprite_frames.get_frame_count("idle"), s.sprite_frames.get_frame_count("miss")])
	var f: AtlasTexture = s.sprite_frames.get_frame_texture("idle", 0)
	print("TEST frame0 region=%s margin=%s size=%s" % [f.region, f.margin, f.get_size()])
	print("TEST cache same dict: ", SS.load_atlas("res://_sparrow_test/test") == SS.load_atlas("res://_sparrow_test/test"))
	s.play_anim("idle", true)
func _process(d: float) -> void:
	t += d
	if t > 0.3 and t - d <= 0.3:
		print("TEST after 0.3s: anim=%s frame=%d playing=%s" % [s.animation, s.frame, s.is_playing()])
		s.play_anim("miss")
		print("TEST switched: anim=%s frame=%d offset=%s" % [s.animation, s.frame, s.offset])
	if t > 0.6:
		print("TEST miss after 0.3s (no loop): frame=%d playing=%s" % [s.frame, s.is_playing()])
		get_tree().quit()
