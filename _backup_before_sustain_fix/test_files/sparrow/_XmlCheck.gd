extends Node
# Temporary test helper: checks NOTE_assets.xml loads.
const SS = preload("res://addons/SparrowSprite/SparrowSprite.gd")
func _ready() -> void:
	var f: Dictionary = SS.load_atlas("res://Sprite/NOTE_assets")
	print("TEST frames=%d arrowLEFT0000=%s purple_hold_piece=%s" % [f.size(), f.has("arrowLEFT0000"), f.has("purple hold piece0000")])
	if f.has("purple hold piece0000"):
		print("TEST purple hold piece region=", f["purple hold piece0000"].region)
	get_tree().quit()
