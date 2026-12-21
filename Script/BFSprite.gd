extends SparrowSprite

@export var hold_time: float = 0.15 ## seconds before going back to "static"

var idle_timer := 0.0


func _ready() -> void:
	# Set these BEFORE super(), because super() builds the animations from them
	atlas_path = "res://Sprite/Boyfriend/BOYFRIEND"
	anims.assign({
		"left": "BF NOTE LEFT",
		"right": "BF NOTE RIGHT",
		"up": "BF NOTE UP",
		"down": "BF NOTE DOWN",
		"idle": "BF idle dance"
	})
	anim_offsets.assign({
	"idle": Vector2(0, 0),
	"left": Vector2(-8, 6),
	"up": Vector2(30, -30),
	"down": Vector2(20, -50),
})
	super()
	play_anim("idle")
	animation_finished.connect(_on_finished)


func press() -> void:
	play_anim("press")
	idle_timer = hold_time


func confirm() -> void:
	play_anim("confirm")
	idle_timer = hold_time


func _process(delta: float) -> void:
	if Input.is_action_pressed("PressLeft"):
		play_anim("left")
	if Input.is_action_pressed("PressUp"):
		play_anim("up")
func _on_finished():
	play_anim("idle")
