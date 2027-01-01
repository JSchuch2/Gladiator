class_name Projectile
extends Area3D
## Flies straight ahead until it hits a gladiator or its lifetime runs out.

@export var speed := 8.0


func _ready() -> void:
	$Lifetime.timeout.connect(queue_free)


func _physics_process(delta: float) -> void:
	position -= basis.z * speed * delta
