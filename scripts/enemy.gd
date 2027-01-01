extends Gladiator
## Every tick the enemy randomly steps left, steps right or stands still.
## Version 0.8 ships with the enemy's speed set to 0, so it stands still until
## `speed` is raised in the inspector.


func _physics_process(delta: float) -> void:
	orbit(randi_range(-1, 1), delta)
