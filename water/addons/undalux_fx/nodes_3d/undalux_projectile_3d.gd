@tool
@icon("res://addons/undalux_fx/icons/projectile.svg")
class_name UndaluxProjectile3D
extends UndaluxEffect3D
## A water bolt: fire() throws one from the node's current position, a trail of droplets
## lagging behind it (undalux_bolt.gdshader), and it bursts into a small splash
## (undalux_splash.gdshader) when it reaches its target. Up to MAX_SHOTS fly at once, so a
## fast-firing caller never waits for the last one to land. This is the Lite cut: one
## shape, and what the bolt hits stays dry. The full pack adds three more shapes and wets
## what the bolt hits.
##
##   $Bolt.fire(-global_basis.z)
##   $Bolt.fire_at(target.global_position)

signal hit(point: Vector3, object: Object)

const BOLT: Shader = preload("res://addons/undalux_fx/shaders/undalux_bolt.gdshader")
const SPLASH: Shader = preload("res://addons/undalux_fx/shaders/undalux_splash.gdshader")

const MAX_SHOTS: int = 6
## Quads per shot in the bolt layer: the core, its mist wisp and 14 spray drops
## (undalux_bolt.gdshader's UD_PER_SHOT).
const BOLT_QUADS: int = 16
## Quads one splash event is drawn with (the splash shader's budget).
const SPLASH_QUADS: int = 43

@export_range(0.5, 100.0, 0.01, "or_greater") var speed: float = _default(&"speed", 9.0)
@export_range(0.5, 200.0, 0.01, "or_greater") var max_range: float = _default(&"max_range", 15.0)
@export_flags_3d_physics var collision_mask: int = 1

var _bolt_mat: ShaderMaterial
var _splash_mat: ShaderMaterial
var _shot_start: Array[Vector4] = []
var _shot_end: Array[Vector4] = []
var _shot_object: Array[Object] = []
var _shot_normal: Array[Vector3] = []
var _shot_hit_fired: Array[bool] = []
var _splash_events: Array[Vector4] = []
var _splash_normals: Array[Vector3] = []
var _splash_strength: Array[float] = []


func _class_defaults() -> Dictionary:
	return {&"fade_time": 0.0, &"light_energy": 0.4, &"light_range": 2.0}


## How big and how stretched the core is, how fast it flies relative to `speed`, how heavy
## the trail is and how much water the impact throws. Lite has the one shape, the round drop.
func _style_look() -> Dictionary[StringName, float]:
	return {&"shape": 0.0, &"radius": 0.26, &"stretch": 3.0, &"speed": 1.0,
		&"tail_gravity": 3.0, &"splash": 1.4}


## Metres per second the bolt actually flies at.
func effective_speed() -> float:
	return maxf(speed * _style_look()[&"speed"], 0.1)


func is_one_shot() -> bool:
	return true


func get_duration() -> float:
	# Worst-case travel time (full max_range) plus enough for the impact splash this shot
	# ends with to fade, so a lone fire() never goes invisible mid-splash.
	return max_range / effective_speed() + 1.2


func _extent() -> Vector3:
	return Vector3.ONE * (max_range + 1.0)


func _emitter_transform() -> Transform3D:
	# Shots are stored in world space at the moment they are fired (see fire()); the node's
	# own transform must not retroactively drag an already-flying bolt around.
	return Transform3D.IDENTITY


## Fires from the node's current position along `dir` (normalized). A physics raycast up to
## max_range decides where it lands; with no hit it flies the full range.
func fire(dir: Vector3) -> void:
	var d: Vector3 = dir.normalized() if dir.length_squared() > 0.0001 else Vector3(0.0, 0.0, -1.0)
	var from: Vector3 = global_position
	var to: Vector3 = from + d * max_range
	var object: Object = null
	# What the shot hit, guessed from the way the bolt flew (the raycast below replaces it
	# with the real surface normal when there is one).
	var n: Vector3 = _guess_normal(d)
	if is_inside_tree() and not Engine.is_editor_hint():
		var world3: World3D = get_world_3d()
		var space: PhysicsDirectSpaceState3D = world3.direct_space_state if world3 else null
		if space:
			var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to)
			q.collision_mask = collision_mask
			var res: Dictionary = space.intersect_ray(q)
			if not res.is_empty():
				to = res.get("position", to)
				object = res.get("collider", null)
				n = res.get("normal", n)
	_push_shot(from, to, object, n)


## Fires straight at a known world point (for callers that already resolved the target, e.g.
## aiming at a locked-on enemy). Only a short ray across the aimed point is cast, to read the
## surface it lies on, so the splash and the wet mark face the way that surface does.
func fire_at(world_point: Vector3) -> void:
	var from: Vector3 = global_position
	var to: Vector3 = world_point
	var n: Vector3 = _guess_normal(world_point - from)
	# The guess is the reverse of the flight leaned toward UP, which for a shot that lands
	# on the face of a crate is tens of degrees off the face. The aimed point can also be a
	# little inside the surface.
	var d: Vector3 = (world_point - from).normalized() if from.distance_squared_to(world_point) > 0.0001 else Vector3.ZERO
	if d != Vector3.ZERO and is_inside_tree() and not Engine.is_editor_hint():
		var world3: World3D = get_world_3d()
		var space: PhysicsDirectSpaceState3D = world3.direct_space_state if world3 else null
		if space:
			var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(world_point - d * 0.3, world_point + d * 0.3)
			q.collision_mask = collision_mask
			var res: Dictionary = space.intersect_ray(q)
			if not res.is_empty():
				to = res.get("position", to)
				n = res.get("normal", n)
	_push_shot(from, to, null, n)


## Which way the surface a shot ends on probably faces, for the shots that never cast a ray
## (fire_at(), and fire() when nothing is hit). Facing the shooter is right for a bolt thrown
## flat into a wall and wrong for one lobbed down at the floor, so the guess leans toward UP
## by how steeply the shot was falling.
func _guess_normal(dir: Vector3) -> Vector3:
	var d: Vector3 = dir.normalized() if dir.length_squared() > 0.0001 else Vector3(0.0, 0.0, -1.0)
	# x1.8: a shot that is falling at all is far more likely to end on the floor than on a
	# wall.
	var n: Vector3 = (-d).lerp(Vector3.UP, clampf(-d.y * 1.8, 0.0, 1.0))
	return n.normalized() if n.length_squared() > 0.0001 else Vector3.UP


func _push_shot(from: Vector3, to: Vector3, object: Object, normal: Vector3 = Vector3.UP) -> void:
	if _shot_start.size() >= MAX_SHOTS:
		_shot_start.remove_at(0)
		_shot_end.remove_at(0)
		_shot_object.remove_at(0)
		_shot_normal.remove_at(0)
		_shot_hit_fired.remove_at(0)
	var travel: float = maxf(from.distance_to(to), 0.05) / effective_speed()
	_shot_start.append(Vector4(from.x, from.y, from.z, get_time()))
	_shot_end.append(Vector4(to.x, to.y, to.z, travel))
	_shot_object.append(object)
	_shot_normal.append(normal)
	_shot_hit_fired.append(false)
	trigger()


func _build() -> void:
	_bolt_mat = null
	_splash_mat = null
	var bm: ArrayMesh = UndaluxMeshes.quads(MAX_SHOTS * BOLT_QUADS)
	_bolt_mat = make_layer(BOLT, bm, 0)
	var sq: ArrayMesh = UndaluxMeshes.quads(MAX_SHOTS * SPLASH_QUADS)
	_splash_mat = make_layer(SPLASH, sq, 0)


func _tick(_delta: float) -> void:
	if _bolt_mat == null:
		return
	var look: Dictionary[StringName, float] = _style_look()
	_bolt_mat.set_shader_parameter("core_shape", look[&"shape"])
	_bolt_mat.set_shader_parameter("core_radius", look[&"radius"] * world_scale())
	_bolt_mat.set_shader_parameter("core_stretch", look[&"stretch"])
	_bolt_mat.set_shader_parameter("tail_gravity", look[&"tail_gravity"])
	var t: float = get_time()
	var start_arr: PackedVector4Array = PackedVector4Array()
	var end_arr: PackedVector4Array = PackedVector4Array()
	for i in MAX_SHOTS:
		if i < _shot_start.size():
			start_arr.append(_shot_start[i])
			end_arr.append(_shot_end[i])
			_check_landed(i, t)
		else:
			start_arr.append(Vector4(0.0, 0.0, 0.0, -999.0))
			end_arr.append(Vector4(0.0, 0.0, -1.0, 0.05))
	_bolt_mat.set_shader_parameter("ud_shot_start", start_arr)
	_bolt_mat.set_shader_parameter("ud_shot_end", end_arr)
	_push_splash()


func _check_landed(i: int, t: float) -> void:
	if _shot_hit_fired[i]:
		return
	var start_t: float = _shot_start[i].w
	var travel: float = _shot_end[i].w
	if t < start_t + travel:
		return
	_shot_hit_fired[i] = true
	var point: Vector3 = Vector3(_shot_end[i].x, _shot_end[i].y, _shot_end[i].z)
	var object: Object = _shot_object[i]
	_add_splash(point, t, _shot_normal[i] if i < _shot_normal.size() else Vector3.UP)
	hit.emit(point, object)


func _add_splash(point: Vector3, time: float, normal: Vector3 = Vector3.UP) -> void:
	if _splash_events.size() >= MAX_SHOTS:
		_splash_events.remove_at(0)
		_splash_normals.remove_at(0)
		_splash_strength.remove_at(0)
	_splash_events.append(Vector4(point.x, point.y, point.z, time))
	# The shot's own normal comes along, so a bolt that hits a wall sprays out of the wall.
	_splash_normals.append(normal.normalized() if normal.length_squared() > 0.0001 else Vector3.UP)
	# Strength only scales size and alpha in the shader, not the element count.
	_splash_strength.append(_style_look()[&"splash"])


func _push_splash() -> void:
	var pos_time: PackedVector4Array = PackedVector4Array()
	var normal_strength: PackedVector4Array = PackedVector4Array()
	for i in MAX_SHOTS:
		if i < _splash_events.size():
			pos_time.append(_splash_events[i])
			var n: Vector3 = _splash_normals[i]
			normal_strength.append(Vector4(n.x, n.y, n.z, _splash_strength[i]))
		else:
			pos_time.append(Vector4(0.0, 0.0, 0.0, -999.0))
			normal_strength.append(Vector4(0.0, 1.0, 0.0, 0.0))
	_splash_mat.set_shader_parameter("ud_ev_pos_time", pos_time)
	_splash_mat.set_shader_parameter("ud_ev_normal_strength", normal_strength)
