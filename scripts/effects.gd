class_name Effects
extends RefCounted
## Bursts and trails of small glowing sparks.

static var _shrink: CurveTexture
static var _blocks := {}


## Throws `amount` sparks out from `at` in every direction. Removes itself when done.
static func burst(parent: Node, at: Vector3, color: Color, amount := 20, speed := 1.6, size := 0.016) -> void:
	var particles := GPUParticles3D.new()
	particles.amount = amount
	particles.lifetime = 0.55
	particles.one_shot = true
	particles.explosiveness = 1.0
	particles.process_material = _motion(180.0, speed * 0.35, speed, Vector3(0, -3.0, 0))
	particles.draw_pass_1 = block(color, size)
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.position = at
	parent.add_child(particles)
	particles.emitting = true
	particles.finished.connect(particles.queue_free)


## Sets up `particles` to shed sparks behind whatever carries it.
static func trail(particles: GPUParticles3D, color: Color) -> void:
	particles.amount = 40
	particles.lifetime = 0.4
	particles.local_coords = false
	particles.process_material = _motion(180.0, 0.05, 0.3, Vector3(0, 0.25, 0))
	particles.process_material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	particles.process_material.emission_box_extents = Vector3(0.12, 0.01, 0.05)
	particles.draw_pass_1 = block(color, 0.014)
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## A glowing spark mesh, shared between everything of the same colour and size.
static func block(color: Color, size: float) -> SphereMesh:
	var key := "%s %s" % [color.to_html(), size]
	if not _blocks.has(key):
		var mesh := SphereMesh.new()
		mesh.radius = size * 0.5
		mesh.height = size
		mesh.radial_segments = 8
		mesh.rings = 4
		mesh.material = glowing(color, 1.5)
		_blocks[key] = mesh
	return _blocks[key]


## A material that shines with its own light. The arena's glow is strong, so a
## strength much over 1 turns to plain white.
static func glowing(color: Color, strength: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.albedo_color = Color(color.r * strength, color.g * strength, color.b * strength)
	return material


static func _motion(spread: float, slowest: float, fastest: float, gravity: Vector3) -> ParticleProcessMaterial:
	if _shrink == null:
		var curve := Curve.new()
		curve.add_point(Vector2(0, 1))
		curve.add_point(Vector2(1, 0))
		_shrink = CurveTexture.new()
		_shrink.curve = curve
	var motion := ParticleProcessMaterial.new()
	motion.direction = Vector3.UP
	motion.spread = spread
	motion.initial_velocity_min = slowest
	motion.initial_velocity_max = fastest
	motion.gravity = gravity
	motion.damping_min = 1.0
	motion.damping_max = 2.0
	motion.scale_min = 0.5
	motion.scale_max = 1.3
	motion.scale_curve = _shrink
	return motion
