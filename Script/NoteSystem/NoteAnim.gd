extends SparrowSprite
class_name NoteAnim

@export var noteHolder:NoteHolder
# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	atlas_path = "res://Sprite/NOTE_assets"
	anims.assign({
		"idle":noteHolder.noteColorHold,
		"press":noteHolder.noteColorPress,
		"confirm":noteHolder.noteColorConfirm
	})
	super()
	centered = true
	play_anim("idle")
#	anim_offsets.assign({
#	"idle": Vector2(0, 0),
#	"left": Vector2(-8, 6),
#	"up": Vector2(30, -30),
#	"down": Vector2(20, -50),
#})

	pass # Replace with function body.
