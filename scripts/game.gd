extends Node3D
## Connects the fighters to the HUD and ends the match when one of them dies.

const WIN_SCREEN := "res://scenes/win_screen.tscn"
const LOSE_SCREEN := "res://scenes/lose_screen.tscn"

@onready var player: Gladiator = $Player
@onready var enemy: Gladiator = $Enemy


func _ready() -> void:
	player.health_changed.connect($HUD/PlayerHealth.show_health)
	enemy.health_changed.connect($HUD/EnemyHealth.show_health)
	$HUD/PlayerHealth.show_health(player.health)
	$HUD/EnemyHealth.show_health(enemy.health)
	player.died.connect(_end_match.bind(LOSE_SCREEN))
	enemy.died.connect(_end_match.bind(WIN_SCREEN))


func _end_match(screen: String) -> void:
	# Deaths are reported from a physics callback, so wait until it is over.
	get_tree().change_scene_to_file.call_deferred(screen)
