class_name Gladiator
extends Node3D
## Shared behaviour for the player and the enemy: health, orbiting around the middle of
## the arena, firing sword slashes and being hit by them.

signal health_changed(health: int)
signal died

const MAX_HEALTH := 100
const PROJECTILE_DAMAGE := 10
const ARENA_CENTER := Vector3.ZERO
const PROJECTILE := preload("res://scenes/projectile.tscn")

## Orbit speed in degrees per second.
@export var speed := 50.0
## Colour of the slashes this gladiator fires.
@export var slash_color := Color(1.0, 0.2, 0.22)

var health := MAX_HEALTH

@onready var model: KnightModel = $Model
@onready var hurtbox: Area3D = $Hurtbox
@onready var muzzle: Marker3D = $Muzzle
@onready var shoot_sound: AudioStreamPlayer = $ShootSound
@onready var hit_sound: AudioStreamPlayer = $HitSound


func _ready() -> void:
	hurtbox.area_entered.connect(_on_hurtbox_area_entered)


## Where this gladiator stands around the arena, in radians.
func arena_angle() -> float:
	return atan2(position.x - ARENA_CENTER.x, position.z - ARENA_CENTER.z)


## Moves around the arena edge while always facing the center.
## `direction` is -1 for the gladiator's left, 1 for its right, 0 to stand still.
func orbit(direction: float, delta: float) -> void:
	var angle := deg_to_rad(speed) * direction * delta
	position = ARENA_CENTER + (position - ARENA_CENTER).rotated(Vector3.UP, angle)
	rotate_y(angle)
	model.strafe = direction


## Swings the sword and sends a slash flying straight ahead.
func attack() -> void:
	model.attack()
	shoot_sound.play()

	# Slashes start one unit ahead of the muzzle and fly where it points.
	var projectile := PROJECTILE.instantiate() as Projectile
	projectile.color = slash_color
	projectile.shooter = self
	projectile.transform = muzzle.global_transform.translated_local(Vector3.FORWARD)
	get_parent().add_child(projectile)
	projectile.reset_physics_interpolation()
	Effects.burst(get_parent(), projectile.position, slash_color, 10, 1.0, 0.012)


func _on_hurtbox_area_entered(area: Area3D) -> void:
	var projectile := area as Projectile
	if projectile == null or health <= 0:
		return
	Effects.burst(get_parent(), projectile.position, projectile.color, 26)
	projectile.queue_free()
	hit_sound.play()
	model.hurt()
	health = maxi(health - PROJECTILE_DAMAGE, 0)
	health_changed.emit(health)
	if health == 0:
		_die()


func _die() -> void:
	set_physics_process(false)
	set_process_unhandled_input(false)
	model.strafe = 0.0
	model.die()
	Effects.burst(get_parent(), global_position, model.accent, 60, 2.4, 0.02)
	died.emit()
