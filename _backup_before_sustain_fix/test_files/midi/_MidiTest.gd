extends Node
# Temporary test helper: parses the test chart and prints the result.
func _ready() -> void:
	var notes := MidiParser.load_chart("res://Charts/test_chart.mid", 0.15)
	for n in notes:
		print("TEST note time=%.4f hold=%.4f pitch=%d" % [n[0], n[1], n[2]])
	print("TEST count=%d" % notes.size())
	get_tree().quit()
