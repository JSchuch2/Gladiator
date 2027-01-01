extends Node3D
## The arena with both knights in it, shown live behind the menus.

enum Moment {
	FACE_OFF,   ## Both on guard, before a fight.
	VICTORY,    ## The player salutes over the fallen enemy.
	DEFEAT,     ## The enemy salutes over the fallen player.
}

@export var moment := Moment.FACE_OFF

var _time := 0.0

@onready var player: KnightModel = $Player
@onready var enemy: KnightModel = $Enemy
@onready var camera: Camera3D = $Camera


func _ready() -> void:
	match moment:
		# The loser falls on its back, away from the winner, so both stand further
		# toward the winner's side to keep it in view.
		Moment.VICTORY:
			player.position.x = -0.34
			enemy.position.x = 0.06
			enemy.lie_dead()
			player.salute = 1.0
		Moment.DEFEAT:
			player.position.x = -0.02
			enemy.position.x = 0.32
			player.lie_dead()
			enemy.salute = 1.0
	_process(0.0)


## The camera drifts slowly from side to side. The knights stand right of the middle,
## leaving the left of the screen for the menu.
func _process(delta: float) -> void:
	_time += delta
	var drift := sin(_time * 0.22)
	camera.look_at_from_position(
			Vector3(-0.3 + drift * 0.14, 0.25 + 0.015 * sin(_time * 0.37), 1.3),
			Vector3(-0.3 + drift * 0.04, 0.2, 0.0))
