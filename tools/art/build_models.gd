extends SceneTree
## Builds the game's 3D models: the knight's armour, its sword, the slash and the arena floor.
##
## The knight follows the pixel-art sprite (steel plate over black, a glowing plume, glowing
## shoulder trim and blade, a gold hilt) but is modelled as a full suit of plate armour.
## It is laid out in metres, standing at the origin and facing +Z, then shrunk to game size.
## Each moving part is saved as its own mesh, measured from the joint it turns on.
##
## Run it again after changing anything here:
##   godot --headless --path . -s tools/art/build_models.gd

const OUT := "res://assets/models/"
const SCALE := 0.2
## Turns a shape built upward so that it runs forward instead (used for the feet).
const ALONG_Z := Basis(Vector3.RIGHT, Vector3.BACK, Vector3.UP)


class Surface:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()


var _surfaces := {}
var _pivot := Vector3.ZERO
var _mirror := false
var _scale := SCALE


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	_part("knight_pelvis", Vector3(0, 0.96, 0), _pelvis)
	_part("knight_torso", Vector3(0, 1.10, 0), _torso)
	_part("knight_head", Vector3(0, 1.56, 0), _head)
	for right: bool in [false, true]:
		var side := -1.0 if right else 1.0
		var tag := "_r" if right else "_l"
		_part("knight_upper_arm" + tag, Vector3(side * 0.22, 1.47, 0), _upper_arm, right)
		_part("knight_forearm" + tag, Vector3(side * 0.24, 1.17, 0), _forearm.bind(right), right)
		_part("knight_thigh" + tag, Vector3(side * 0.105, 0.93, 0), _thigh, right)
		_part("knight_shin" + tag, Vector3(side * 0.105, 0.50, 0), _shin, right)
		_part("knight_foot" + tag, Vector3(side * 0.105, 0.085, 0), _foot, right)
	_part("knight_sword", Vector3.ZERO, _sword)
	_scale = 1.0
	_part("slash", Vector3.ZERO, _slash)
	_save(_floor(3.7, 7.5), "arena_floor")
	quit()


# ---------------------------------------------------------------- the knight

func _pelvis() -> void:
	var hips := {"segs": 48, "n": 2.3}
	# Mail skirt under the plates.
	_loft("mail", [[1.00, 0.170, 0.128, 0.124], [0.90, 0.198, 0.148, 0.146], [0.80, 0.208, 0.156, 0.158]], hips.merged({"cap_end": true}))
	# Three hoops of plate below the waist, each lapping over the next.
	for lame in 3:
		var top := 1.118 - lame * 0.055
		var wide := 0.151 + lame * 0.014
		var keys := []
		for step: Vector2 in [Vector2(0.0, 0.0), Vector2(0.55, 0.7), Vector2(1.0, 1.0)]:
			var rx := wide + 0.020 * step.y
			keys.append([top - 0.073 * step.x, rx, rx * 0.78, rx * 0.71])
		_loft("steel", keys, hips)
		_hoop("steel", keys[2], 0.0035, hips)
	# Plates hanging over the thighs, the sides and the seat.
	for arc: Vector3 in [Vector3(6, 64, 0.74), Vector3(-64, -6, 0.74), Vector3(70, 120, 0.84), Vector3(-120, -70, 0.84), Vector3(126, 234, 0.83)]:
		var hang := hips.merged({"arc": Vector2(arc.x, arc.y)})
		var keys := [[0.955, 0.210, 0.164, 0.160], [(0.955 + arc.z) / 2.0, 0.222, 0.178, 0.170], [arc.z, 0.216, 0.175, 0.168]]
		_loft("steel", keys, hang)
		_hoop("steel", keys[2], 0.0035, hang)
	_hoop("leather", [1.088, 0.158, 0.124, 0.112], 0.005, hips.merged({"tall": 0.016}))
	_ball("gold", Vector3(0, 1.088, 0.129), Vector3(0.022, 0.018, 0.007))
	# The empty scabbard on the left hip.
	var mouth := Vector3(0.205, 1.04, 0.0)
	var tip := Vector3(0.295, 0.42, -0.30)
	var scabbard := PackedVector3Array()
	for i in 7:
		scabbard.append(mouth.lerp(tip, i / 6.0))
	_sweep("leather", scabbard, false, Vector3.RIGHT, 0.032, 0.011, PackedFloat32Array([1, 1, 1, 0.97, 0.9, 0.78, 0.55]))
	_sweep("gold", PackedVector3Array([mouth.lerp(tip, -0.01), mouth.lerp(tip, 0.07)]), false, Vector3.RIGHT, 0.036, 0.014)
	_sweep("gold", PackedVector3Array([mouth.lerp(tip, 0.9), mouth.lerp(tip, 1.02)]), false, Vector3.RIGHT, 0.024, 0.012, PackedFloat32Array([1.0, 0.6]))


func _torso() -> void:
	var plate := {"segs": 48, "n": 2.3}
	var cuirass := _keys([
		[1.085, 0.148, 0.116, 0.106, 0, 0, 0.004],
		[1.14, 0.154, 0.127, 0.110, 0, 0, 0.008],
		[1.22, 0.176, 0.150, 0.122, 0, 0, 0.014],
		[1.31, 0.200, 0.166, 0.135, 0, 0, 0.017],
		[1.39, 0.206, 0.157, 0.139, 0, 0, 0.011],
		[1.45, 0.188, 0.133, 0.129, 0, 0, 0.004],
		[1.495, 0.145, 0.104, 0.108],
		[1.528, 0.094, 0.086, 0.090]])
	_loft("steel", cuirass, plate)
	# The seam where the belly plate laps over the breastplate.
	_hoop("steel", _sample(cuirass, 1.175), 0.0035, plate)
	# Collar.
	var collar := [[1.495, 0.118, 0.106, 0.108], [1.528, 0.088, 0.090, 0.090], [1.575, 0.075, 0.081, 0.079], [1.61, 0.079, 0.085, 0.083]]
	_loft("steel", collar, plate)
	_hoop("steel", collar[3], 0.005, plate)
	for side: float in [-1.0, 1.0]:
		_ball("mail", Vector3(side * 0.215, 1.462, 0), Vector3.ONE * 0.078)
	# A glowing stone set in the breastplate.
	_ball("glow", Vector3(0, 1.352, 0.178), Vector3(0.011, 0.014, 0.007))
	_hoop("gold", [0, 0.014, 0.017], 0.0035, {"at": Vector3(0, 1.352, 0.179), "basis": ALONG_Z, "segs": 20})


func _head() -> void:
	var helm := {"segs": 56, "n": 2.2}
	var skull := _keys([
		[1.590, 0.072, 0.082, 0.078],
		[1.625, 0.092, 0.104, 0.096, 0, 0, 0.010],
		[1.675, 0.101, 0.116, 0.108, 0, 0, 0.026],
		[1.735, 0.104, 0.116, 0.118, 0, 0, 0.010],
		[1.795, 0.100, 0.108, 0.116],
		[1.840, 0.086, 0.092, 0.100],
		[1.870, 0.064, 0.068, 0.074],
		[1.887, 0.036, 0.038, 0.042],
		[1.894, 0.0, 0.0, 0.0]])
	_loft("steel", skull, helm)
	_hoop("steel", skull[0], 0.005, helm)

	# The visor: a second plate over the face, drawn out to a point.
	var visor := _keys([
		[1.640, 0.096, 0.108, 0.100, 0, 0, 0.030],
		[1.685, 0.102, 0.116, 0.108, 0, 0, 0.055],
		[1.735, 0.104, 0.116, 0.118, 0, 0, 0.030],
		[1.790, 0.100, 0.109, 0.116, 0, 0, 0.006]])
	var face := helm.merged({"arc": Vector2(-84, 84), "grow": 0.006})
	_loft("steel", visor, face)
	_hoop("steel", visor[0], 0.004, face)
	_hoop("steel", visor[3], 0.004, face)
	_loft("slit", [_sample(visor, 1.741), _sample(visor, 1.758)], helm.merged({"arc": Vector2(-60, 60), "grow": 0.0072, "straight": true}))
	_loft("glow", [_sample(visor, 1.7475), _sample(visor, 1.7518)], helm.merged({"arc": Vector2(-52, 52), "grow": 0.0078, "straight": true}))
	# Breathing holes and the pins the visor turns on.
	for side: float in [-1.0, 1.0]:
		for row in 2:
			for hole in 4:
				var at := _oval_point(_sample(visor, 1.672 + row * 0.018), helm.merged({"grow": 0.0065}), deg_to_rad(side * (24 + hole * 7)))
				_ball("slit", at, Vector3.ONE * 0.0038, {"rows": 4, "segs": 8})
		_ball("gold", Vector3(side * 0.111, 1.742, 0.005), Vector3(0.007, 0.016, 0.016))

	# The comb running over the crown, and the socket the plume stands in.
	var ridge := PackedVector3Array()
	for y: float in [1.77, 1.80, 1.83, 1.855, 1.875, 1.888]:
		ridge.append(_oval_point(_sample(skull, y), helm, 0.0))
	ridge.append(Vector3(0, 1.894, 0))
	for y: float in [1.888, 1.875, 1.855, 1.83, 1.80, 1.76, 1.72, 1.68, 1.64]:
		ridge.append(_oval_point(_sample(skull, y), helm, PI))
	var taper := PackedFloat32Array()
	for i in ridge.size():
		taper.append(minf(1.0, 0.35 + 0.33 * mini(i, ridge.size() - 1 - i)))
	_sweep("steel", ridge, false, Vector3.RIGHT, 0.011, 0.0065, taper)
	_sweep("gold", PackedVector3Array([Vector3(0, 1.872, -0.034), Vector3(0, 1.90, -0.046), Vector3(0, 1.925, -0.054)]), false, Vector3.RIGHT, 0.011, 0.011, PackedFloat32Array([1.25, 1.0, 0.85]))


func _upper_arm() -> void:
	var arm := {"at": Vector3(0.24, 0, 0), "segs": 28}
	_loft("steel", [[1.46, 0.064, 0.068], [1.32, 0.060, 0.064], [1.19, 0.052, 0.056]], arm)
	_ball("mail", Vector3(0.24, 1.17, 0), Vector3.ONE * 0.053)
	# Shoulder plate with a glowing rim, and two smaller plates stepping down the arm.
	_ball("steel", Vector3(0.255, 1.452, 0), Vector3(0.125, 0.105, 0.138), {"lat": Vector2(-14, 90), "segs": 44, "rows": 12})
	_hoop("glow", [1.4266, 0.1213, 0.1339], 0.0045, {"at": Vector3(0.255, 0, 0), "segs": 44})
	# A raised rib over the top of the shoulder.
	_hoop("steel", [0, 0.128, 0.108], 0.004, {"at": Vector3(0.255, 1.452, 0), "basis": ALONG_Z, "segs": 44, "arc": Vector2(-80, 80), "tall": 0.006})
	for lame in 2:
		var top := 1.44 - lame * 0.058
		var wide := 0.108 - lame * 0.010
		var deep := 0.120 - lame * 0.012
		var under := {"at": Vector3(0.257, 0, 0), "arc": Vector2(-55, 235), "segs": 44}
		_loft("steel", [[top, wide - 0.006, deep - 0.006], [top - 0.04, wide, deep], [top - 0.07, wide + 0.003, deep + 0.003]], under)
		_hoop("steel", [top - 0.07, wide + 0.003, deep + 0.003], 0.0035, under)


func _forearm(fist: bool) -> void:
	var arm := {"at": Vector3(0.24, 0, 0), "segs": 28}
	# Elbow cup and its wing.
	_ball("steel", Vector3(0.24, 1.17, -0.008), Vector3(0.062, 0.066, 0.068))
	_ball("steel", Vector3(0.298, 1.17, -0.005), Vector3(0.012, 0.050, 0.050))
	_loft("steel", [[1.14, 0.050, 0.053], [1.06, 0.057, 0.061], [0.97, 0.046, 0.048], [0.915, 0.040, 0.042]], arm)
	# Gauntlet: a flared cuff with a glowing rim, then the hand.
	_loft("steel", [[1.005, 0.064, 0.066], [0.96, 0.052, 0.054], [0.92, 0.044, 0.046]], arm)
	_hoop("glow", [1.005, 0.064, 0.066], 0.0035, arm)
	if fist:
		_ball("steel", Vector3(0.24, 0.86, 0), Vector3(0.045, 0.055, 0.050))
		for knuckle in 3:
			_hoop("steel", [0.84 + knuckle * 0.02, 0.046, 0.051], 0.0028, arm.merged({"arc": Vector2(-70, 70)}))
	else:
		_ball("steel", Vector3(0.24, 0.85, 0.006), Vector3(0.034, 0.066, 0.048))


func _thigh() -> void:
	var leg := {"at": Vector3(0.105, 0, 0), "segs": 32, "n": 2.2}
	var plate := _keys([[0.97, 0.096, 0.106, 0.108], [0.84, 0.094, 0.104, 0.108], [0.68, 0.079, 0.088, 0.088], [0.56, 0.066, 0.073, 0.070]])
	_loft("steel", plate, leg)
	_hoop("steel", _sample(plate, 0.575), 0.004, leg)
	_ball("mail", Vector3(0.105, 0.50, -0.004), Vector3.ONE * 0.062)


func _shin() -> void:
	var leg := {"at": Vector3(0.105, 0, 0), "segs": 32, "n": 2.2}
	# Knee cup and its wing.
	_ball("steel", Vector3(0.105, 0.50, 0.018), Vector3(0.066, 0.072, 0.075))
	_ball("steel", Vector3(0.169, 0.50, 0.008), Vector3(0.011, 0.055, 0.050))
	_loft("steel", [
		[0.475, 0.057, 0.062, 0.060, 0, 0, 0.004],
		[0.38, 0.064, 0.066, 0.086, 0, 0, 0.009],
		[0.26, 0.053, 0.055, 0.068, 0, 0, 0.009],
		[0.14, 0.044, 0.047, 0.052, 0, 0, 0.004],
		[0.08, 0.047, 0.055, 0.055]], leg)


func _foot() -> void:
	var foot := {"at": Vector3(0.105, 0, 0), "basis": ALONG_Z, "segs": 28, "n": 2.5}
	# Heel to pointed toe: how far forward, half width, height above and below the middle,
	# and how high the middle is.
	var shape := _keys([
		[-0.088, 0.0, 0.0, 0.0, 0.045],
		[-0.082, 0.026, 0.030, 0.030, 0.040],
		[-0.055, 0.044, 0.060, 0.038, 0.040],
		[0.0, 0.053, 0.075, 0.040, 0.042],
		[0.05, 0.056, 0.050, 0.038, 0.040],
		[0.11, 0.055, 0.034, 0.034, 0.036],
		[0.17, 0.042, 0.026, 0.026, 0.028],
		[0.215, 0.020, 0.016, 0.014, 0.018],
		[0.235, 0.0, 0.0, 0.0, 0.012]])
	_loft("steel", shape, foot)
	for along: float in [0.055, 0.09, 0.125, 0.16]:
		_hoop("steel", _sample(shape, along), 0.003, foot.merged({"arc": Vector2(-95, 95)}))


## The sword stands upright with the middle of its grip at the origin.
func _sword() -> void:
	# Blade: how high, half its width, half its thickness, half the width of its flat.
	var blade := [[0.06, 0.029, 0.0060, 0.011], [0.60, 0.022, 0.0045, 0.008], [0.80, 0.016, 0.0032, 0.005], [0.895, 0.0, 0.0, 0.0]]
	var rows: Array[PackedVector3Array] = []
	var middles := PackedVector3Array()
	for key: Array in blade:
		var y: float = key[0]
		var w: float = key[1]
		var t: float = key[2]
		var f: float = key[3]
		rows.append(PackedVector3Array([Vector3(-w, y, 0), Vector3(-f, y, t), Vector3(f, y, t), Vector3(w, y, 0), Vector3(f, y, -t), Vector3(-f, y, -t)]))
		middles.append(Vector3(0, y, 0))
	_grid("blade", rows, middles, true, false, true)
	# The glowing channel down both flats.
	for face: float in [-1.0, 1.0]:
		var strip: Array[PackedVector3Array] = []
		var spine := PackedVector3Array()
		for key: Array in [[0.075, 0.0092, 0.0066], [0.60, 0.0066, 0.0051], [0.74, 0.0, 0.0040]]:
			strip.append(PackedVector3Array([Vector3(-key[1], key[0], face * key[2]), Vector3(key[1], key[0], face * key[2])]))
			spine.append(Vector3(0, key[0], 0))
		_grid("glow", strip, spine, false, false, true)
	# Crossguard, grip bound with wire, and a wheel pommel.
	var guard := PackedVector3Array()
	var taper := PackedFloat32Array()
	for i in 11:
		var x := lerpf(-0.115, 0.115, i / 10.0)
		guard.append(Vector3(x, 0.05 + 0.014 * pow(x / 0.115, 2.0), 0))
		taper.append(1.1 - 0.4 * absf(x) / 0.115)
	_sweep("gold", guard, false, Vector3.BACK, 0.011, 0.009, taper)
	for side: float in [-1.0, 1.0]:
		_ball("gold", Vector3(side * 0.118, 0.064, 0), Vector3.ONE * 0.013, {"rows": 6, "segs": 12})
	_ball("gold", Vector3(0, 0.052, 0), Vector3(0.030, 0.016, 0.014))
	var grip := _keys([[-0.062, 0.012, 0.0135], [-0.005, 0.0145, 0.016], [0.045, 0.0125, 0.014]])
	_loft("leather", grip, {"segs": 16})
	for y: float in [-0.045, -0.02, 0.005, 0.03]:
		_hoop("gold", _sample(grip, y), 0.0022, {"segs": 16})
	_ball("gold", Vector3(0, -0.085, 0), Vector3(0.027, 0.027, 0.013))


## The slash a sword throws: a flat crescent flying point first toward -Z.
## "edge" is the whole blade of light and "core" the hotter streak inside it.
func _slash() -> void:
	const RADIUS := 0.17
	const STEPS := 28
	const AROUND := 12
	for layer: String in ["edge", "core"]:
		var rows: Array[PackedVector3Array] = []
		var middles := PackedVector3Array()
		for s in STEPS + 1:
			var along := lerpf(-1.0, 1.0, float(s) / STEPS)
			var angle := deg_to_rad(62.0) * along
			var fade := pow(maxf(1.0 - along * along, 0.0), 0.75)
			var out := Vector3(sin(angle), 0, -cos(angle))
			var middle := out * RADIUS + Vector3(0, 0, RADIUS * 0.78)
			var wide := 0.034 * fade * (1.0 if layer == "edge" else 0.45)
			var tall := 0.010 * fade * (1.0 if layer == "edge" else 1.3)
			var row := PackedVector3Array()
			for a in AROUND:
				var turn := TAU * a / AROUND
				# Drawn out to a sharper edge on the leading side.
				var reach := wide * (1.3 if cos(turn) > 0.0 else 0.75)
				row.append(middle + out * cos(turn) * reach + Vector3.UP * sin(turn) * tall)
			rows.append(row)
			middles.append(middle)
		_grid(layer, rows, middles, true)


# ---------------------------------------------------------------- shapes

## A skin pulled over a stack of ovals. Each key is one oval:
##   [how far along, half width, half depth in front, half depth behind,
##    shift forward, shift sideways, how far the front is drawn out to a keel]
## Options: at, basis, segs, n (2 = oval, more = squarer), arc (degrees, 0 = front,
## 90 = the knight's left), grow (added to every radius), straight (no rounding between
## keys), flat (faceted), cap_start, cap_end.
func _loft(material: String, raw_keys: Array, o := {}) -> void:
	var keys := _keys(raw_keys)
	var straight: bool = o.get("straight", false)
	var steps: int = 1 if straight else o.get("sub", 6)
	var rows: Array[PackedVector3Array] = []
	var middles := PackedVector3Array()
	for i in (keys.size() - 1) * steps + 1:
		var key := _between(keys, float(i) / steps, straight)
		rows.append(_oval(key, o))
		middles.append(_oval_middle(key, o))
	_grid(material, rows, middles, not o.has("arc"), false, o.get("flat", false))
	if o.get("cap_start", false):
		_cap(material, rows[0], middles[0], middles[1])
	if o.get("cap_end", false):
		_cap(material, rows[-1], middles[-1], middles[-2])


## A ball, or a slice of one between two latitudes (`lat`, in degrees).
func _ball(material: String, centre: Vector3, radii: Vector3, o := {}) -> void:
	var rows: int = o.get("rows", 10)
	var lat: Vector2 = o.get("lat", Vector2(-90, 90))
	var keys := []
	for r in rows + 1:
		var angle := deg_to_rad(lerpf(lat.x, lat.y, float(r) / rows))
		var wide := cos(angle) if cos(angle) > 1e-5 else 0.0
		keys.append([radii.y * sin(angle), radii.x * wide, radii.z * wide])
	_loft(material, keys, o.merged({"at": centre, "straight": true, "segs": o.get("segs", 20)}, true))


## A rolled edge or band following one oval. `thick` is how far it stands out, and the
## option `tall` how far it runs up and down.
func _hoop(material: String, raw_key: Variant, thick: float, o := {}) -> void:
	var basis: Basis = o.get("basis", Basis.IDENTITY)
	_sweep(material, _oval(_key(raw_key), o), not o.has("arc"), basis.y, thick, o.get("tall", thick))


## A rod following `path`. Its cross-section is an oval, `hint_radius` toward `hint` and
## `side_radius` across it; `taper` scales it at each point of the path.
func _sweep(material: String, path: PackedVector3Array, closed: bool, hint: Vector3, side_radius: float, hint_radius: float, taper := PackedFloat32Array(), around := 8) -> void:
	var rows: Array[PackedVector3Array] = []
	var middles := PackedVector3Array()
	var count := path.size()
	for i in count:
		var tangent := (path[_step(i, 1, count, closed)] - path[_step(i, -1, count, closed)]).normalized()
		var side := tangent.cross(hint).normalized()
		var up := side.cross(tangent).normalized()
		var size := taper[i] if taper.size() > i else 1.0
		var row := PackedVector3Array()
		for a in around:
			var turn := TAU * a / around
			row.append(path[i] + side * cos(turn) * side_radius * size + up * sin(turn) * hint_radius * size)
		rows.append(row)
		middles.append(path[i])
	if not closed:
		# Close both ends.
		for end: int in [0, -1]:
			var shut := PackedVector3Array()
			shut.resize(around)
			shut.fill(path[end])
			var beyond := path[end] + (path[end] - path[1 if end == 0 else -2]).normalized() * 0.001
			if end == 0:
				rows.insert(0, shut)
				middles.insert(0, beyond)
			else:
				rows.append(shut)
				middles.append(beyond)
	_grid(material, rows, middles, true, closed)


func _keys(raw_keys: Array) -> Array[PackedFloat32Array]:
	var keys: Array[PackedFloat32Array] = []
	for raw: Variant in raw_keys:
		keys.append(_key(raw))
	return keys


func _key(raw: Variant) -> PackedFloat32Array:
	var key := PackedFloat32Array([0, 0, 0, 0, 0, 0, 0])
	var given: int = raw.size()
	for i in given:
		key[i] = raw[i]
	if given < 3:
		key[2] = key[1]
	if given < 4:
		key[3] = key[2]
	return key


## The oval part of the way between two keys; `at` counts keys, so 1.5 is halfway
## between the second and third.
func _between(keys: Array[PackedFloat32Array], at: float, straight: bool) -> PackedFloat32Array:
	var last := keys.size() - 1
	var i := clampi(int(floor(at)), 0, last - 1)
	var t := at - i
	var key := PackedFloat32Array([0, 0, 0, 0, 0, 0, 0])
	for part in 7:
		var from: float = keys[i][part]
		var to: float = keys[i + 1][part]
		if straight or part == 0:
			key[part] = lerpf(from, to, t)
		else:
			key[part] = cubic_interpolate(from, to, keys[maxi(i - 1, 0)][part], keys[mini(i + 2, last)][part], t)
	for part in [1, 2, 3]:
		key[part] = maxf(key[part], 0.0)
	return key


## The oval at a given distance along a loft.
func _sample(keys: Array[PackedFloat32Array], along: float) -> PackedFloat32Array:
	for i in keys.size() - 1:
		var from := keys[i][0]
		var to := keys[i + 1][0]
		if (along - from) * (along - to) <= 0.0:
			return _between(keys, i + (along - from) / (to - from), false)
	return keys[-1]


func _oval(key: PackedFloat32Array, o: Dictionary) -> PackedVector3Array:
	var segments: int = o.get("segs", 32)
	var from := 0.0
	var to := TAU
	var count := segments
	if o.has("arc"):
		var arc: Vector2 = o.arc
		from = deg_to_rad(arc.x)
		to = deg_to_rad(arc.y)
		segments = maxi(3, ceili(segments * (to - from) / TAU))
		count = segments + 1
	var points := PackedVector3Array()
	for s in count:
		points.append(_oval_point(key, o, lerpf(from, to, float(s) / segments)))
	return points


func _oval_point(key: PackedFloat32Array, o: Dictionary, angle: float) -> Vector3:
	var squareness: float = o.get("n", 2.0)
	var grow: float = o.get("grow", 0.0)
	var power := 2.0 / squareness
	var s := sin(angle)
	var c := cos(angle)
	var rx := key[1]
	var rz := key[2] if c >= 0.0 else key[3]
	# An oval squeezed to nothing stays a point, so ends close cleanly.
	rx = rx + grow if rx > 1e-6 else 0.0
	rz = rz + grow if rz > 1e-6 else 0.0
	var x := rx * signf(s) * pow(absf(s), power)
	var z := rz * signf(c) * pow(absf(c), power) + key[6] * pow(maxf(c, 0.0), 5.0)
	var at: Vector3 = o.get("at", Vector3.ZERO)
	var basis: Basis = o.get("basis", Basis.IDENTITY)
	return at + basis * Vector3(x + key[5], key[0], z + key[4])


func _oval_middle(key: PackedFloat32Array, o: Dictionary) -> Vector3:
	var at: Vector3 = o.get("at", Vector3.ZERO)
	var basis: Basis = o.get("basis", Basis.IDENTITY)
	return at + basis * Vector3(key[5], key[0], key[4])


# ---------------------------------------------------------------- meshes

func _part(file: String, pivot: Vector3, build: Callable, mirror := false) -> void:
	_surfaces = {}
	_pivot = pivot
	_mirror = mirror
	build.call()
	var mesh := ArrayMesh.new()
	var names := _surfaces.keys()
	names.sort()
	for material: String in names:
		var surface: Surface = _surfaces[material]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = surface.points
		arrays[Mesh.ARRAY_NORMAL] = surface.normals
		arrays[Mesh.ARRAY_INDEX] = surface.indices
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_name(mesh.get_surface_count() - 1, material)
	_save(mesh, file)


func _save(mesh: ArrayMesh, file: String) -> void:
	var triangles := 0
	for surface in mesh.get_surface_count():
		triangles += mesh.surface_get_array_index_len(surface) / 3
	var error := ResourceSaver.save(mesh, OUT + file + ".res")
	print("%s: %d surfaces, %d triangles, %s" % [file, mesh.get_surface_count(), triangles, error_string(error)])


func _surface(material: String) -> Surface:
	if not _surfaces.has(material):
		_surfaces[material] = Surface.new()
	return _surfaces[material]


## Moves a point from the standing knight to where it sits in the part being built.
func _place(point: Vector3) -> Vector3:
	if _mirror:
		point.x = -point.x
	return (point - _pivot) * _scale


func _step(i: int, by: int, count: int, wrap: bool) -> int:
	return posmod(i + by, count) if wrap else clampi(i + by, 0, count - 1)


## Adds a sheet of points, `rows` by columns, smoothly shaded unless `flat`. `middles`
## holds a point inside the shape for each row, to tell outside from inside.
func _grid(material: String, rows: Array[PackedVector3Array], middles: PackedVector3Array, wrap_columns: bool, wrap_rows := false, flat := false) -> void:
	var surface := _surface(material)
	var row_count := rows.size()
	var column_count := rows[0].size()
	var points: Array[PackedVector3Array] = []
	var centres := PackedVector3Array()
	for r in row_count:
		var row := PackedVector3Array()
		for point in rows[r]:
			row.append(_place(point))
		points.append(row)
		centres.append(_place(middles[r]))

	var normals: Array[PackedVector3Array] = []
	var outward := 0.0
	for r in row_count:
		var row := PackedVector3Array()
		for c in column_count:
			var across := points[r][_step(c, 1, column_count, wrap_columns)] - points[r][_step(c, -1, column_count, wrap_columns)]
			var along := points[_step(r, 1, row_count, wrap_rows)][c] - points[_step(r, -1, row_count, wrap_rows)][c]
			var normal := across.cross(along)
			if normal.length_squared() < 1e-22:
				normal = Vector3.ZERO
			else:
				normal = normal.normalized()
				outward += signf(normal.dot(points[r][c] - centres[r]))
			row.append(normal)
		normals.append(row)
	for r in row_count:
		for c in column_count:
			if normals[r][c] == Vector3.ZERO:
				# A row squeezed to a point faces straight out of the end.
				normals[r][c] = (centres[r] - centres[1 if r == 0 else r - 1]).normalized()
			elif outward < 0.0:
				normals[r][c] = -normals[r][c]

	var base := surface.points.size()
	if not flat:
		for r in row_count:
			surface.points.append_array(points[r])
			surface.normals.append_array(normals[r])
	for r in (row_count if wrap_rows else row_count - 1):
		var r2 := (r + 1) % row_count
		for c in (column_count if wrap_columns else column_count - 1):
			var c2 := (c + 1) % column_count
			var corners: Array[Vector2i] = [Vector2i(r, c), Vector2i(r, c2), Vector2i(r2, c2), Vector2i(r2, c)]
			for triangle: Array in [[0, 1, 2], [0, 2, 3]]:
				var a: Vector2i = corners[triangle[0]]
				var b: Vector2i = corners[triangle[1]]
				var c3: Vector2i = corners[triangle[2]]
				var face := (points[b.x][b.y] - points[a.x][a.y]).cross(points[c3.x][c3.y] - points[a.x][a.y])
				if face.length_squared() < 1e-26:
					continue
				var facing := normals[a.x][a.y] + normals[b.x][b.y] + normals[c3.x][c3.y]
				# Godot shows the side where the corners run clockwise.
				if face.dot(facing) > 0.0:
					var swap := b
					b = c3
					c3 = swap
				if flat:
					var normal := face.normalized() * (1.0 if face.dot(facing) > 0.0 else -1.0)
					for corner: Vector2i in [a, b, c3]:
						surface.indices.append(surface.points.size())
						surface.points.append(points[corner.x][corner.y])
						surface.normals.append(normal)
				else:
					for corner: Vector2i in [a, b, c3]:
						surface.indices.append(base + corner.x * column_count + corner.y)


## Closes the end of a loft with a flat face. `inside` is any point further in.
func _cap(material: String, ring: PackedVector3Array, middle: Vector3, inside: Vector3) -> void:
	var surface := _surface(material)
	var centre := _place(middle)
	var normal := (centre - _place(inside)).normalized()
	var base := surface.points.size()
	surface.points.append(centre)
	surface.normals.append(normal)
	for point in ring:
		surface.points.append(_place(point))
		surface.normals.append(normal)
	for i in ring.size():
		var a := base + 1 + i
		var b := base + 1 + (i + 1) % ring.size()
		var face := (surface.points[a] - centre).cross(surface.points[b] - centre)
		surface.indices.append_array(PackedInt32Array([base, b, a] if face.dot(normal) > 0.0 else [base, a, b]))


## A flat disc. Its first texture coordinates cover `texture_width` metres once, the second
## repeat every 0.6 metres for the fine grain.
func _floor(radius: float, texture_width: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SEGMENTS := 160
	for i in SEGMENTS:
		var a := Vector3(radius, 0, 0).rotated(Vector3.UP, TAU * i / SEGMENTS)
		var b := Vector3(radius, 0, 0).rotated(Vector3.UP, TAU * (i + 1) / SEGMENTS)
		for point: Vector3 in [Vector3.ZERO, b, a]:
			tool.set_normal(Vector3.UP)
			tool.set_tangent(Plane(Vector3.RIGHT, 1.0))
			tool.set_uv(Vector2(point.x, point.z) / texture_width + Vector2(0.5, 0.5))
			tool.set_uv2(Vector2(point.x, point.z) / 0.6)
			tool.add_vertex(point)
	var mesh := tool.commit()
	mesh.surface_set_name(0, "stone")
	return mesh
