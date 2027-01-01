class_name Plume
extends Node3D
## A horsehair plume. A few chains of points are blown about and dragged behind the helmet
## they stand on, and hundreds of hairs follow the chains.

## Chains that are simulated.
const GUIDES := 10
## Points along each chain.
const LINKS := 8
## Hairs drawn.
const HAIRS := 560
## Length of the longest hairs.
const LENGTH := 0.15

## How fast the hair gives up its own motion, per second.
const DRAG := 5.0
## How far the wind carries the tips, for each metre a second it blows.
const PUSH := 0.2
## How hard the hair springs back to its shape, at the root and at the tip, per second.
const STIFF_ROOT := 45.0
const STIFF_TIP := 6.0
const GRAVITY := Vector3(0, -1.2, 0)

@export var color := Color(0.012, 0.663, 0.957): set = set_color
## How brightly the hair shines by itself.
@export var shine := 0.3: set = set_shine

## Balls the hair cannot enter: [node, place in that node, radius].
var blockers: Array[Array] = []
## Height the hair cannot fall below.
var floor_height := -INF
## The breeze, in metres a second. The arena floats in open sky, so there is always some.
var wind := Vector3(0.65, 0.0, 0.3)

static var _hair: ArrayMesh
static var _rest: Array[PackedVector3Array] = []

var _points: Array[PackedVector3Array] = []
var _before: Array[PackedVector3Array] = []
var _skeleton: Skeleton3D
var _material := StandardMaterial3D.new()
var _root_before := Vector3.INF
var _time := randf() * 20.0


func _ready() -> void:
	if _hair == null:
		_grow()
	_skeleton = Skeleton3D.new()
	_skeleton.top_level = true
	_skeleton.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for guide in GUIDES:
		for link in LINKS:
			var bone := _skeleton.add_bone("%d_%d" % [guide, link])
			_skeleton.set_bone_rest(bone, Transform3D(Basis.IDENTITY, _rest[guide][link]))
	add_child(_skeleton)
	_skeleton.global_transform = Transform3D.IDENTITY

	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_material.vertex_color_use_as_albedo = true
	_material.roughness = 0.45
	_material.emission_enabled = true
	set_color(color)
	var hair := MeshInstance3D.new()
	hair.mesh = _hair
	hair.material_override = _material
	_skeleton.add_child(hair)
	hair.skeleton = hair.get_path_to(_skeleton)


func set_color(to: Color) -> void:
	color = to
	_material.albedo_color = Color(to.r * 0.75, to.g * 0.75, to.b * 0.75)
	_material.emission = to
	_material.emission_energy_multiplier = shine


func set_shine(to: float) -> void:
	shine = to
	_material.emission_energy_multiplier = to


func _process(delta: float) -> void:
	var frame := get_global_transform_interpolated()
	var step := minf(delta, 1.0 / 30.0)
	if step <= 0.0:
		return
	var size := frame.basis.get_scale().x       # the wearer may be shown larger than life
	var carried := frame.origin - _root_before
	if _points.is_empty() or carried.length() > 0.5 * size:
		_settle(frame)
		carried = Vector3.ZERO
	_root_before = frame.origin
	_time += step

	var balls: Array[Vector4] = []
	for blocker in blockers:
		var node: Node3D = blocker[0]
		var at: Vector3 = node.get_global_transform_interpolated() * (blocker[1] as Vector3)
		balls.append(Vector4(at.x, at.y, at.z, blocker[2] * size))

	# The hair is blown by the breeze, which comes in gusts, and by the wind of the
	# wearer's own movement, so it streams out behind a running knight.
	var gust := 0.65 + 0.35 * sin(_time * 0.9) * sin(_time * 2.3 + 1.0)
	var blown := (wind * size * gust - carried / step) * (PUSH * step)
	var air := carried
	var keep := exp(-DRAG * step)
	var fall := GRAVITY * size * step * step
	for guide in GUIDES:
		var points := _points[guide]
		var before := _before[guide]
		var rest := _rest[guide]
		points[0] = frame * rest[0]
		for link in range(1, LINKS):
			var along := float(link) / (LINKS - 1)
			var point := points[link]
			var moved := air + (point - before[link] - air) * keep
			before[link] = point
			# A slow wave runs down the plume, so it never hangs quite still.
			var wave := Vector3(sin(_time * 2.3 - link * 0.8 + guide * 1.7), 0.35 * sin(_time * 3.1 - link * 0.6 + guide), cos(_time * 1.7 - link * 0.7 + guide * 0.9)) * (0.012 * along * along)
			var home := frame * (rest[link] + wave)
			point = (point + moved + fall + blown * along).lerp(home, 1.0 - exp(-lerpf(STIFF_ROOT, STIFF_TIP, along) * step))
			# Hair does not stretch.
			var length := rest[link].distance_to(rest[link - 1]) * size
			point = points[link - 1] + (point - points[link - 1]).normalized() * length
			for ball in balls:
				var from := point - Vector3(ball.x, ball.y, ball.z)
				if from.length_squared() < ball.w * ball.w:
					point = Vector3(ball.x, ball.y, ball.z) + from.normalized() * ball.w
			point.y = maxf(point.y, floor_height)
			points[link] = point
		_points[guide] = points
		_before[guide] = before

	var turned := frame.basis.get_rotation_quaternion()
	for guide in GUIDES:
		var points := _points[guide]
		var rest := _rest[guide]
		for link in LINKS:
			var next := mini(link + 1, LINKS - 1)
			var last := maxi(link - 1, 0)
			var was := (turned * (rest[next] - rest[last])).normalized()
			var now := (points[next] - points[last]).normalized()
			var bone := guide * LINKS + link
			_skeleton.set_bone_pose_position(bone, points[link])
			_skeleton.set_bone_pose_scale(bone, Vector3.ONE * size)
			_skeleton.set_bone_pose_rotation(bone, (Quaternion(was, now) * turned) if was.dot(now) > -0.999 else turned)


## Puts every hair where it hangs at rest.
func _settle(frame: Transform3D) -> void:
	_points.clear()
	_before.clear()
	for guide in GUIDES:
		var points := PackedVector3Array()
		for link in LINKS:
			points.append(frame * _rest[guide][link])
		_points.append(points)
		_before.append(points.duplicate())


## Works out how the plume hangs at rest and builds the hairs, once for every plume.
static func _grow() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 7
	_rest.clear()
	for guide in GUIDES:
		# The chains fan out sideways; the middle ones sweep furthest back.
		var side := lerpf(-1.0, 1.0, float(guide) / (GUIDES - 1))
		var back := 1.0 - absf(side)
		# They leave the socket upward and backward, arch over and fall down the back.
		var start := Vector3(side * 0.2, 0.75, -0.62 - 0.1 * back + random.randf_range(-0.08, 0.08)).normalized()
		var end := Vector3(side * 0.3, -0.95, -0.22 - 0.1 * back).normalized()
		var link_length := LENGTH / (LINKS - 1) * random.randf_range(0.72, 1.05)
		var points := PackedVector3Array([Vector3(side * 0.004, 0, 0)])
		for link in range(1, LINKS):
			var bend := pow((link - 0.5) / (LINKS - 1), 0.85)
			points.append(points[link - 1] + start.slerp(end, bend) * link_length)
		_rest.append(points)

	const STEPS := 9
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var indices := PackedInt32Array()
	for hair in HAIRS:
		# Each hair lies between two neighbouring chains.
		var guide := random.randi_range(0, GUIDES - 2)
		var share := random.randf()
		var reach := random.randf_range(0.5, 1.0) * (LINKS - 1)
		var offset := Vector3(random.randf_range(-1, 1), random.randf_range(-1, 1), random.randf_range(-1, 1)) * 0.003
		var across := Vector3(random.randf_range(-1, 1), random.randf_range(-1, 1), random.randf_range(-1, 1)).normalized()
		var width := random.randf_range(0.0011, 0.0019)
		var shade := random.randf_range(0.35, 1.0)
		var base := vertices.size()
		var middles := PackedVector3Array()
		for step in STEPS:
			var at := reach * step / (STEPS - 1)
			var link := mini(int(at), LINKS - 2)
			var part := at - link
			var a := _rest[guide][link].lerp(_rest[guide][link + 1], part)
			var b := _rest[guide + 1][link].lerp(_rest[guide + 1][link + 1], part)
			middles.append(a.lerp(b, share) + offset * (0.5 + 1.3 * at / (LINKS - 1)))
		for step in STEPS:
			var along := float(step) / (STEPS - 1)
			var tangent := (middles[mini(step + 1, STEPS - 1)] - middles[maxi(step - 1, 0)]).normalized()
			var side := tangent.cross(across).normalized()
			var normal := side.cross(tangent).normalized()
			var at := reach * along
			var link := mini(int(at), LINKS - 2)
			var part := at - link
			var half := width * (1.0 - 0.7 * along * along)
			var tone := shade * lerpf(0.6, 1.0, along)
			for edge: float in [-1.0, 1.0]:
				vertices.append(middles[step] + side * half * edge)
				normals.append(normal)
				colors.append(Color(tone, tone, tone))
				bones.append_array(PackedInt32Array([guide * LINKS + link, guide * LINKS + link + 1, (guide + 1) * LINKS + link, (guide + 1) * LINKS + link + 1]))
				weights.append_array(PackedFloat32Array([(1 - share) * (1 - part), (1 - share) * part, share * (1 - part), share * part]))
			if step > 0:
				var at_row := base + step * 2
				indices.append_array(PackedInt32Array([at_row - 2, at_row - 1, at_row, at_row, at_row - 1, at_row + 1]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_INDEX] = indices
	_hair = ArrayMesh.new()
	_hair.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_hair.surface_set_name(0, "hair")
