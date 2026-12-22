extends SparrowSprite
class_name NoteColor

@export var arrow:Arrow
# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	await get_tree().process_frame
	atlas_path = "res://Sprite/NOTE_assets"
	#print(arrow.note.noteColorSpawn)
	anims.assign({
		"idle":arrow.note.noteColorSpawn
	})
	super()
	centered = true
	play_anim("idle")

	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass
