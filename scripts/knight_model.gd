class_name KnightModel
extends Node3D
## A knight in plate armour. Gives the armour its materials and moves the body for standing
## guard, sidestepping, sword cuts, being hit and dying.

## Colour of the glowing plume, shoulder and gauntlet trim, eye slit and blade.
@export var accent := Color(0.012, 0.663, 0.957)
## Colour of the armour plates.
@export var armor := Color(0.68, 0.70, 0.74)

## Height of the ankle joint above the ground when the foot is flat.
const ANKLE := 0.017
const GLOW := 0.55

## -1 while stepping to the knight's left, 1 to its right, 0 standing.
var strafe := 0.0
## 1 while standing with the sword drawn back, about to cut.
var brace := 0.0
## 1 while holding the sword aloft in victory.
var salute := 0.0

static var _scuffs: NoiseTexture2D
static var _dents: NoiseTexture2D
static var _links: NoiseTexture2D

var _materials := {}
var _time := randf() * 10.0
var _stride := 0.0
var _move := 0.0
var _cut := 0.0        # how far the sword arm has left its guard for a cut
var _swing := 0.0      # how far through the cut it is
var _flinch := 0.0
var _braced := 0.0
var _saluting := 0.0
var _fall := 0.0
var _cut_tween: Tween

@onready var body: Node3D = $Body
@onready var hips: Node3D = $Body/Hips
@onready var torso: Node3D = $Body/Hips/Torso
@onready var head: Node3D = $Body/Hips/Torso/Head
@onready var plume: Plume = $Body/Hips/Torso/Head/Plume
@onready var arm_l: Node3D = $Body/Hips/Torso/ArmL
@onready var arm_r: Node3D = $Body/Hips/Torso/ArmR
@onready var fore_l: Node3D = $Body/Hips/Torso/ArmL/ForearmL
@onready var fore_r: Node3D = $Body/Hips/Torso/ArmR/ForearmR
@onready var sword: Node3D = $Body/Hips/Torso/ArmR/ForearmR/Sword
@onready var leg_l: Node3D = $Body/Hips/LegL
@onready var leg_r: Node3D = $Body/Hips/LegR
@onready var shin_l: Node3D = $Body/Hips/LegL/ShinL
@onready var shin_r: Node3D = $Body/Hips/LegR/ShinR
@onready var foot_l: Node3D = $Body/Hips/LegL/ShinL/FootL
@onready var foot_r: Node3D = $Body/Hips/LegR/ShinR/FootR
@onready var _hips_height := hips.position.y


func _ready() -> void:
	if _scuffs == null:
		_scuffs = _noise(0.012, false, FastNoiseLite.TYPE_SIMPLEX_SMOOTH)
		_dents = _noise(0.05, true, FastNoiseLite.TYPE_SIMPLEX_SMOOTH)
		_links = _noise(0.09, true, FastNoiseLite.TYPE_CELLULAR)
	# Worn, not mirror bright: under the arena's strong glow a polished plate turns to white.
	var steel := _metal(armor, 1.0, 1.0)
	steel.roughness_texture = _scuffs
	steel.normal_enabled = true
	steel.normal_texture = _dents
	steel.normal_scale = 0.1
	steel.uv1_triplanar = true
	steel.uv1_scale = Vector3.ONE * 9.0
	var mail := _metal(Color(0.07, 0.07, 0.08), 0.6, 0.5)
	mail.normal_enabled = true
	mail.normal_texture = _links
	mail.normal_scale = 1.2
	mail.uv1_triplanar = true
	mail.uv1_scale = Vector3.ONE * 55.0
	var glow := _metal(accent, 0.0, 0.35)
	glow.emission = accent
	glow.emission_energy_multiplier = GLOW
	_materials = {
		"steel": steel,
		"blade": _metal(armor.lerp(Color.WHITE, 0.3), 1.0, 0.32),
		"mail": mail,
		"leather": _metal(Color(0.09, 0.055, 0.035), 0.0, 0.7),
		"gold": _metal(Color(0.9, 0.66, 0.2), 1.0, 0.42),
		"slit": _metal(Color(0.005, 0.005, 0.005), 0.0, 1.0),
		"glow": glow,
	}
	for part: MeshInstance3D in find_children("*", "MeshInstance3D"):
		for surface in part.mesh.get_surface_count():
			var material: StandardMaterial3D = _materials.get(part.mesh.surface_get_name(surface))
			if material:
				part.set_surface_override_material(surface, material)

	plume.color = accent
	plume.blockers = [
		[head, Vector3(0, 0.036, 0), 0.0275],
		[torso, Vector3(0, 0.048, -0.002), 0.039],
		[arm_l, Vector3(0.007, -0.004, 0), 0.03],
		[arm_r, Vector3(-0.007, -0.004, 0), 0.03],
	]


static func _noise(frequency: float, bumps: bool, type: FastNoiseLite.NoiseType) -> NoiseTexture2D:
	var noise := FastNoiseLite.new()
	noise.noise_type = type
	noise.frequency = frequency
	var texture := NoiseTexture2D.new()
	texture.width = 256
	texture.height = 256
	texture.seamless = true
	texture.generate_mipmaps = true
	texture.as_normal_map = bumps
	texture.bump_strength = 6.0
	texture.noise = noise
	if not bumps:
		# Used for roughness: between satin and dull.
		var ramp := Gradient.new()
		ramp.colors = PackedColorArray([Color(0.38, 0.38, 0.38), Color(0.62, 0.62, 0.62)])
		texture.color_ramp = ramp
	return texture


func _metal(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = roughness
	material.cull_mode = BaseMaterial3D.CULL_DISABLED   # plates are open shells
	material.emission_enabled = true                    # black until the knight is hit
	material.emission = Color.WHITE
	material.emission_energy_multiplier = 0.0
	return material


func _process(delta: float) -> void:
	_time += delta
	_move = move_toward(_move, strafe if _fall == 0.0 else 0.0, delta * 7.0)
	var pace := absf(_move)
	_stride += delta * 13.0 * pace
	var side := -signf(_move)               # 1 while stepping toward the knight's left
	var reach := sin(_stride) * pace * side
	var lift_l := maxf(cos(_stride) * side, 0.0) * pace
	var lift_r := maxf(-cos(_stride) * side, 0.0) * pace
	var breath := sin(_time * 2.1)
	_braced = move_toward(_braced, brace if _fall == 0.0 else 0.0, delta * 7.0)
	var cut := maxf(_cut, _braced)
	_saluting = move_toward(_saluting, salute if _fall == 0.0 else 0.0, delta * 2.5)
	var aloft := smoothstep(0.0, 1.0, _saluting)
	var slack := _fall
	var alive := 1.0 - _fall

	# Legs: left foot forward, knees soft; sidesteps spread and close them in turn.
	var crouch := 0.08 * pace + 0.12 * _flinch + 0.08 * cut
	_bend_leg(leg_l, shin_l, lerpf(-0.26 - crouch - lift_l * 0.35, -0.05, slack), lerpf(0.08 + reach * 0.28, 0.14, slack), lerpf(0.36 + crouch * 2.0 + lift_l * 0.7, 0.12, slack))
	_bend_leg(leg_r, shin_r, lerpf(0.12 - crouch - lift_r * 0.35, 0.03, slack), lerpf(-0.10 - reach * 0.28, -0.16, slack), lerpf(0.22 + crouch * 2.0 + lift_r * 0.7, 0.25, slack))

	var twist := lerpf(0.12, lerpf(-0.4, 0.5, _swing), cut) * alive
	hips.basis = _turn(twist * 0.3, _move * 0.16 * alive, -0.1 * _flinch * alive)
	torso.basis = _turn(twist * 0.7, -_move * 0.07, 0.06 + breath * 0.012 - _flinch * 0.3)
	head.basis = _turn(-twist * 0.8, -_move * 0.08, -0.04 + _flinch * 0.3 - slack * 0.25)

	# Sword arm: on guard with the blade upright, or cutting across from right to left.
	var guard := _turn(0.0, -0.22 - breath * 0.01, -0.30)
	var cutting := _turn(-0.8, -0.5, -0.9).slerp(_turn(0.85, -0.1, -1.25), _swing)
	arm_r.basis = guard.slerp(cutting, cut).slerp(_turn(0.0, -0.3, -2.75), aloft).slerp(_turn(0.0, -1.0, 0.15), slack)
	fore_r.basis = Basis(Vector3.RIGHT, lerpf(lerpf(lerpf(-1.25 + breath * 0.03, lerpf(-1.1, -0.25, _swing), cut), -0.2, aloft), -0.35, slack))
	var tilt := lerpf(lerpf(0.2, lerpf(0.6, 1.0, _swing), cut), 1.5, aloft)
	sword.basis = Basis(Vector3.RIGHT, PI / 2.0 + tilt) * Basis(Vector3.UP, 1.4 * cut)
	arm_l.basis = _turn(0.0, 0.2 + pace * 0.1 + _flinch * 0.3, -0.2 + cut * 0.5).slerp(_turn(0.0, 1.0, 0.15), slack)
	fore_l.basis = Basis(Vector3.RIGHT, lerpf(-0.6 - cut * 0.3 + breath * 0.03, -0.3, slack))

	# Stand the lower foot on the ground, and keep both feet flat on it.
	hips.position.y = _hips_height
	var ankle_l := hips.transform * leg_l.transform * shin_l.transform * foot_l.position
	var ankle_r := hips.transform * leg_r.transform * shin_r.transform * foot_r.position
	hips.position.y += (ANKLE - minf(ankle_l.y, ankle_r.y)) * alive
	foot_l.basis = (hips.basis * leg_l.basis * shin_l.basis).inverse().slerp(Basis.IDENTITY, slack)
	foot_r.basis = (hips.basis * leg_r.basis * shin_r.basis).inverse().slerp(Basis.IDENTITY, slack)

	# Dead knights lie on their backs.
	body.rotation.x = -_fall * 1.48
	body.position.y = _fall * 0.027
	plume.floor_height = global_position.y + 0.003


## A turn to face `yaw` to the left, then lean `roll` to the right, then tip `pitch` forward.
func _turn(yaw: float, roll: float, pitch: float) -> Basis:
	return Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, roll) * Basis(Vector3.RIGHT, pitch)


func _bend_leg(thigh: Node3D, shin: Node3D, forward: float, out: float, knee: float) -> void:
	thigh.basis = Basis(Vector3.BACK, out) * Basis(Vector3.RIGHT, forward)
	shin.basis = Basis(Vector3.RIGHT, knee)


## Cuts across from right to left, then comes back on guard.
func attack() -> void:
	if _cut_tween:
		_cut_tween.kill()
	_swing = 0.0
	_cut_tween = create_tween()
	_cut_tween.tween_property(self, "_cut", 1.0, 0.03)
	_cut_tween.parallel().tween_property(self, "_swing", 1.0, 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_cut_tween.tween_property(self, "_cut", 0.0, 0.32).set_trans(Tween.TRANS_SINE).set_delay(0.05)


## Flashes white and rocks back.
func hurt() -> void:
	var tween := create_tween().set_parallel()
	tween.tween_method(_flash, 1.6, 0.0, 0.25)
	tween.tween_property(self, "_flinch", 0.0, 0.35).from(1.0).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Falls on its back, and its glow goes out.
func die() -> void:
	if _cut_tween:
		_cut_tween.kill()
	var tween := create_tween().set_parallel()
	tween.tween_property(self, "_fall", 1.0, 0.75).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "_cut", 0.0, 0.2)
	tween.tween_property(_materials.glow, "emission_energy_multiplier", 0.12, 0.9)
	tween.tween_property(plume, "shine", 0.08, 0.9)


## Lies dead from the start, for scenes that open on a fallen knight.
func lie_dead() -> void:
	_fall = 1.0
	_materials.glow.emission_energy_multiplier = 0.12
	plume.shine = 0.08


func _flash(strength: float) -> void:
	for plate: String in ["steel", "mail", "gold", "leather"]:
		_materials[plate].emission_energy_multiplier = strength
