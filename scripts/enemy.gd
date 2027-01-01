extends Gladiator
## Circles the arena, lines up shots through the middle and sidesteps incoming ones.
##
## A slash flies in a straight line across the arena, so it only lands if the enemy fires
## from exactly opposite the spot where its target will be when the slash gets there.
## Once it reaches that spot it plants its feet and draws its sword back before cutting,
## which is the player's warning, and the moment it can be hit.

## Seconds a slash has to be in the air before the enemy reacts to it.
@export var reaction_time := 0.32
## Share of incoming slashes it tries to sidestep.
@export_range(0.0, 1.0) var dodge_chance := 0.5
## How far off its aim can be, in degrees around the arena.
@export var aim_error := 6.0
## Shortest and longest wait between its shots, in seconds.
@export var shot_wait := Vector2(0.6, 1.4)
## Seconds it stands with its sword drawn back before it cuts.
@export var aim_time := 0.4
## Shortest and longest time it stands recovering after a cut. A slash takes about 0.75 s
## to cross the arena, so one fired at the first sign of its cut lands if it recovers slowly.
@export var recover_wait := Vector2(0.5, 0.8)

## A slash within this distance of passing through the enemy is worth dodging.
const DANGER_WIDTH := 0.45
## It fires when it is this close to the right spot, in degrees.
const FIRE_WINDOW := 3.0

enum Stance { CIRCLING, AIMING, RECOVERING }

## Who it fights. Set by the game.
var target: Gladiator

var _stance := Stance.CIRCLING
var _stance_left := 0.0
var _direction := 0.0
var _rethink_in := 0.0
var _shot_in := 1.5
var _aim_slip := 0.0
var _target_angle := 0.0
var _target_turn := 0.0      # radians per second, smoothed
var _dodges := {}            # slash id -> whether it chose to dodge that slash


func _physics_process(delta: float) -> void:
	if target == null or target.health <= 0:
		orbit(0.0, delta)
		return
	_watch_target(delta)
	_shot_in -= delta
	_rethink_in -= delta

	_stance_left -= delta
	match _stance:
		Stance.AIMING:
			if _stance_left <= 0.0:
				model.brace = 0.0
				attack()
				_stance = Stance.RECOVERING
				_stance_left = randf_range(recover_wait.x, recover_wait.y)
		Stance.RECOVERING:
			if _stance_left <= 0.0:
				_stance = Stance.CIRCLING
				_shot_in = randf_range(shot_wait.x, shot_wait.y)
				_aim_slip = deg_to_rad(randf_range(-aim_error, aim_error))
				_rethink_in = 0.0
		Stance.CIRCLING:
			var dodge := _dodge_direction()
			if dodge != 0.0:
				_direction = dodge
				_rethink_in = 0.15
			elif _rethink_in <= 0.0:
				var ready_soon := _shot_in <= 0.4
				_direction = _chase_direction() if ready_soon else _wander_direction()
				_rethink_in = randf_range(0.12, 0.3) if ready_soon else randf_range(0.9, 2.2)
			if _shot_in <= 0.0 and absf(_off_the_spot()) < deg_to_rad(FIRE_WINDOW):
				_stance = Stance.AIMING
				_stance_left = aim_time
				_direction = 0.0
				model.brace = 1.0
	orbit(_direction, delta)


func _watch_target(delta: float) -> void:
	var angle := target.arena_angle()
	var turn := wrapf(angle - _target_angle, -PI, PI) / delta
	_target_turn = lerpf(_target_turn, turn, 1.0 - exp(-delta * 10.0))
	_target_angle = angle


## How far around the arena it is from the spot a hit has to be fired from, in radians.
func _off_the_spot() -> float:
	var radius := (position - ARENA_CENTER).length()
	var flight_time := (radius * 2.0 - 0.69) / 8.0
	var target_then := _target_angle + _target_turn * (flight_time + aim_time)
	return wrapf(target_then + PI + _aim_slip - arena_angle(), -PI, PI)


func _chase_direction() -> float:
	# A moving target drags the spot along as fast as the enemy can run, so run against
	# it and let the spot come around.
	if absf(_target_turn) > 0.2:
		return -signf(_target_turn)
	var off := _off_the_spot()
	return signf(off) if absf(off) > deg_to_rad(1.5) else 0.0


## Between shots it circles in long, steady runs: never an easy mark, but one a player
## can lead.
func _wander_direction() -> float:
	if randf() < 0.1:
		return 0.0
	if _direction != 0.0 and randf() < 0.5:
		return _direction
	return [-1.0, 1.0].pick_random()


## Which way to step to get clear of the nearest slash that would hit, or 0.
func _dodge_direction() -> float:
	var nearest := INF
	var away := 0.0
	var tangent := Vector3(cos(arena_angle()), 0.0, -sin(arena_angle()))   # where orbit(1) goes
	for slash: Projectile in get_tree().get_nodes_in_group(&"slashes"):
		if slash.shooter == self or slash.age < reaction_time:
			continue
		var id := slash.get_instance_id()
		if not _dodges.has(id):
			if _dodges.size() > 64:
				_dodges.clear()
			_dodges[id] = randf() < dodge_chance
		if not _dodges[id]:
			continue
		var heading := -slash.global_basis.z
		var to_me := global_position - slash.global_position
		var ahead := to_me.dot(heading)
		var miss := to_me - heading * ahead
		miss.y = 0.0
		if ahead < 0.0 or ahead > nearest or miss.length() > DANGER_WIDTH:
			continue
		nearest = ahead
		# Step further toward the side it is already on.
		away = signf(miss.dot(tangent))
		if away == 0.0:
			away = _direction if _direction != 0.0 else 1.0
	return away
