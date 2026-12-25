extends SparrowSprite

@export var hold_time: float = 0.15 ## seconds before going back to "static"

var idle_timer := 0.0
var specialAnim:bool = false

func _ready() -> void:
	# Set these BEFORE super(), because super() builds the animations from them
	atlas_path = "res://Sprite/Boyfriend/BOYFRIEND"
	anims.assign({
		"left": "BF NOTE LEFT",
		"right": "BF NOTE RIGHT",
		"up": "BF NOTE UP",
		"down": "BF NOTE DOWN",
		"idle": "BF idle dance",
		"pose": "BF HEY!!"
	})
	anim_offsets.assign({
	"idle": Vector2(5, 0),
	"left": Vector2(-18, 6),
	"up": Vector2(17, -10),
	"down": Vector2(-5, 25),
	"right": Vector2(48, 5),
	})
	super()
	play_anim("idle")
	animation_finished.connect(_on_finished)

func PlayAnimation(name1, special = false):
	specialAnim = special
	play_anim(name1)
func press() -> void:
	play_anim("press")
	idle_timer = hold_time


func confirm() -> void:
	play_anim("confirm")
	idle_timer = hold_time

@export var isEditor:bool = false
func _process(delta: float) -> void:
	if !isEditor:
		return
	if Input.is_action_pressed("PressLeft"):
		play_anim("left")
	if Input.is_action_pressed("PressUp"):
		play_anim("up")
	if Input.is_action_pressed("PressDown"):
		play_anim("down")
	if Input.is_action_pressed("PressRight"):
		play_anim("right")
	pass
	
func _on_finished():
	if specialAnim:
		specialAnim = false
	elif animation == "idle":
		play_anim("idle")
