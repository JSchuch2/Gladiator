extends Gladiator
## A/D orbit the arena, left click swings the sword and fires a slash.


func _physics_process(delta: float) -> void:
	orbit(Input.get_axis(&"move_left", &"move_right"), delta)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"attack"):
		attack()
