extends Control
class_name NoteHolder

var gameHandler:GameUIScript
@export var noteSide:GameUIScript.NoteSideEn
@export var noteAnim:NoteAnim
@export var start:Control
@export var end:Control
@export var noteColorSpawn:String
@export var noteColorHold:String
@export var noteColorPress:String
@export var noteColorConfirm:String
@export var noteColorHoldPiece:String
@export var noteColorHoldEnd:String

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	if noteColorHoldPiece == "":
		noteColorHoldPiece = noteColorSpawn + " hold piece"
	if noteColorHoldEnd == "":
		noteColorHoldEnd = noteColorSpawn + " hold end"
	gameHandler = get_tree().get_first_node_in_group("GameHandler")
	if noteSide < 4:
		gameHandler.noteHitOpponent.connect(OnNoteHitOpponent)
		noteAnim.animation_finished.connect(OnAnimFinished)
	else:
		gameHandler.noteHit.connect(OnNoteHit)
	pass # Replace with function body.

func _process(_delta: float) -> void:
	if noteSide < 4:
		return
	if Input.is_action_just_pressed(GameUIScript.PressedSide(noteSide)):
		pressed()
	elif Input.is_action_just_released(GameUIScript.PressedSide(noteSide)):
		idle()

func idle():
	noteAnim.play_anim("idle")
func pressed():
	if noteAnim.animation == "confirm":
		return
	noteAnim.play_anim("press")

func confirmed():
	noteAnim.play_anim("confirm")

func OnNoteHit(side: GameUIScript.NoteSideEn,isSustain:bool):
	if side == noteSide && (SustainCondition(isSustain)):
		confirmed()

func OnNoteHitOpponent(side: GameUIScript.NoteSideEn,isSustain:bool):
	if side == noteSide && SustainCondition(isSustain):
		confirmed()

func SustainCondition(isSustain:bool):
	return noteAnim.animation != "confirm" || noteAnim.frame > 2 || !isSustain
func OnAnimFinished():
	if noteAnim.animation == "confirm":
		idle()
