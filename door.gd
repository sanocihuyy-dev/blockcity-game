extends Node3D

var is_open := false

func toggle() -> void:
	is_open = not is_open
	var tw := create_tween()
	tw.tween_property(self, "rotation:y", -PI / 2.0 if is_open else 0.0, 0.4)
