class_name Gladiator
extends Node3D
## Shared behaviour for the player and the enemy: health, taking hits from
## projectiles, and orbiting around the middle of the arena.

signal health_changed(health: int)
signal died

const MAX_HEALTH := 100
const PROJECTILE_DAMAGE := 10
const ARENA_CENTER := Vector3.ZERO

## Orbit speed in degrees per second.
@export var speed := 50.0

var health := MAX_HEALTH

@onready var sprite: AnimatedSprite3D = $Sprite
@onready var hurtbox: Area3D = $Hurtbox


func _ready() -> void:
	hurtbox.area_entered.connect(_on_hurtbox_area_entered)


## Moves around the arena edge while always facing the center.
## `direction` is -1 for the player's left, 1 for their right, 0 to stand still.
func orbit(direction: float, delta: float) -> void:
	var angle := deg_to_rad(speed) * direction * delta
	position = ARENA_CENTER + (position - ARENA_CENTER).rotated(Vector3.UP, angle)
	rotate_y(angle)


func _on_hurtbox_area_entered(area: Area3D) -> void:
	if area is not Projectile or health <= 0:
		return
	area.queue_free()
	health = maxi(health - PROJECTILE_DAMAGE, 0)
	health_changed.emit(health)
	if health == 0:
		died.emit()
