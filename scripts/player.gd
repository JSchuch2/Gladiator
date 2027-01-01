extends Gladiator
## A/D orbit the arena, left click swings the sword and fires a projectile.

const PROJECTILE := preload("res://scenes/projectile.tscn")

@onready var muzzle: Marker3D = $Muzzle
@onready var shoot_sound: AudioStreamPlayer = $ShootSound


func _ready() -> void:
	super()
	sprite.animation_finished.connect(sprite.play.bind(&"idle"))


func _physics_process(delta: float) -> void:
	orbit(Input.get_axis(&"move_left", &"move_right"), delta)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"attack"):
		attack()


func attack() -> void:
	sprite.stop()
	sprite.play(&"attack")
	shoot_sound.play()

	# Projectiles start one unit ahead of the muzzle and fly where it points.
	var projectile := PROJECTILE.instantiate() as Projectile
	projectile.transform = muzzle.global_transform.translated_local(Vector3.FORWARD)
	get_parent().add_child(projectile)
	projectile.reset_physics_interpolation()
