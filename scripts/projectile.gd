class_name Projectile
extends Area3D
## A sword slash. Flies straight ahead until it hits a gladiator or its lifetime runs out.

@export var speed := 8.0

## Set by whoever fires it, before it enters the scene.
var color := Color(1.0, 0.2, 0.22)
var shooter: Node3D
## Seconds since it was fired.
var age := 0.0

@onready var blade: MeshInstance3D = $Blade


func _ready() -> void:
	add_to_group(&"slashes")
	$Lifetime.timeout.connect(queue_free)
	$Light.light_color = color
	Effects.trail($Trail, color)
	for surface in blade.mesh.get_surface_count():
		var core: bool = blade.mesh.surface_get_name(surface) == "core"
		blade.set_surface_override_material(surface, Effects.glowing(color.lerp(Color.WHITE, 0.5) if core else color, 1.5 if core else 1.0))


func _physics_process(delta: float) -> void:
	position -= basis.z * speed * delta
	age += delta


func _process(_delta: float) -> void:
	blade.scale = Vector3.ONE * (1.0 + 0.08 * sin(age * 38.0))
