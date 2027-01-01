extends Node3D
## Connects the fighters to the HUD and ends the match when one of them dies.

const WIN_SCREEN := "res://scenes/win_screen.tscn"
const LOSE_SCREEN := "res://scenes/lose_screen.tscn"
## Seconds the loser gets to fall before the result screen.
const ENDING := 1.3
const RUNE_GLOW := 2.0

var _over := false

@onready var player: Gladiator = $Player
@onready var enemy: Gladiator = $Enemy
@onready var _stone: StandardMaterial3D = $Floor.material_override


func _ready() -> void:
	enemy.target = player
	player.health_changed.connect($HUD/PlayerHealth.show_health)
	enemy.health_changed.connect($HUD/EnemyHealth.show_health)
	$HUD/PlayerHealth.show_health(player.health)
	$HUD/EnemyHealth.show_health(enemy.health)
	player.health_changed.connect(_flare_runes.unbind(1))
	enemy.health_changed.connect(_flare_runes.unbind(1))
	player.died.connect(_end_match.bind(LOSE_SCREEN))
	enemy.died.connect(_end_match.bind(WIN_SCREEN))
	_stone.emission_energy_multiplier = RUNE_GLOW


## The runes in the floor flare up whenever someone is hit.
func _flare_runes() -> void:
	create_tween().tween_property(_stone, "emission_energy_multiplier", RUNE_GLOW, 0.6).from(RUNE_GLOW * 4.0)


func _end_match(screen: String) -> void:
	if _over:
		return
	_over = true
	# Whoever is still standing can't be hit any more.
	player.hurtbox.set_deferred("monitoring", false)
	enemy.hurtbox.set_deferred("monitoring", false)
	await get_tree().create_timer(ENDING, false).timeout
	get_tree().change_scene_to_file(screen)
