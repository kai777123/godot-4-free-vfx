class_name TerraluxDemoStepper
extends Node
## Demo only: the walking person of the footfall, tracks and field scenes. It is the shared demo
## kit's skinned mannequin (TerraluxDemoFigure.walker + TerraluxDemoGait, kit 10) behind the
## small interface the TERRALUX demos were written against (it replaced the box figure that was
## TerraluxDemoFigure before kit 10). It does not own any TERRALUX node: it only says where and
## when a foot touched the floor, and the scene decides whether that is a puff of dust, a print,
## or both. That is also how a buyer wires it up (README: connect your own animation's footstep
## event; the gait reports the same thing through TerraluxDemoGait.foot_down()).
##
##   var fig := TerraluxDemoStepper.new()
##   add_child(fig)                              # the parent must already be in the tree
##   fig.set_route(Vector3(-4, 0, 0), Vector3(4, 0, 0))
##   fig.speed = 1.4
##   fig.foot_down.connect(func(pos: Vector3, yaw: float, left: bool) -> void: ...)

## A foot has touched the floor: where, which way the figure faces, and which foot.
signal foot_down(position: Vector3, yaw: float, left: bool)
## The figure has landed after jump(): where, and how fast it was falling (m/s).
signal landed(position: Vector3, fall_speed: float)

const HEIGHT: float = 1.72

var speed: float = 1.4
var paused: bool = false
## Free walking: the field demo hands over a direction every frame instead of a route.
## Vector3.ZERO means "stand still"; the route (set_route) is used when this is unset.
var free_dir: Vector3 = Vector3.ZERO
## How far from the origin free walking may go, in metres. 0 = no limit.
var bounds: float = 0.0

var _who: Node3D
var _gait: TerraluxDemoGait
var _from: Vector3 = Vector3(-4.0, 0.0, 0.0)
var _to: Vector3 = Vector3(4.0, 0.0, 0.0)
var _forward: bool = true
var _ground_y: float = 0.0
var _routing: bool = false
var _was_free: bool = false
var _held: bool = false
var _issued_speed: float = -1.0
var _prev_down: Array[bool] = [true, true]
var _air: float = -1.0
var _air_time: float = 0.0
var _jump_power: float = 0.0


func _ready() -> void:
	_ensure()


func _ensure() -> void:
	if _who != null or not is_inside_tree():
		return
	_who = TerraluxDemoFigure.walker(self, Vector3.ZERO, 0.0, null, HEIGHT) as Node3D
	var gait_meta: Variant = _who.get_meta(&"gait")
	if gait_meta is TerraluxDemoGait:
		_gait = gait_meta
	_gait.arrived.connect(_on_arrived)


## The two ends of the walk. The figure turns round at each one and keeps going.
func set_route(from: Vector3, to: Vector3) -> void:
	_ensure()
	_from = from
	_to = to
	_forward = true
	_ground_y = from.y
	_who.position = from
	_face(to)
	_routing = false
	_was_free = false


## Stands still at a point, still facing the way it was going.
func stand_at(at: Vector3) -> void:
	_ensure()
	_ground_y = at.y
	_who.position = at
	speed = 0.0
	_routing = false
	_gait.idle()


## Jumps, and emits `landed` when it touches down. `power` is how high, in metres.
func jump(power: float = 1.1) -> void:
	if _air >= 0.0:
		return
	_jump_power = maxf(power, 0.1)
	# A throw of height h under 9.8 m/s/s takes 2*sqrt(2h/g) and comes down at sqrt(2gh).
	_air_time = 2.0 * sqrt(2.0 * _jump_power / 9.8)
	_air = 0.0


func is_airborne() -> bool:
	return _air >= 0.0


func yaw() -> float:
	return _who.rotation.y if _who != null else 0.0


## Where the feet are: the point the footstep effects belong at.
func ground_point() -> Vector3:
	if _who == null:
		return Vector3.ZERO
	return Vector3(_who.global_position.x, _ground_y, _who.global_position.z)


func _process(delta: float) -> void:
	if _who == null:
		return
	if paused:
		if not _held:
			_held = true
			_gait.freeze_pose()
		return
	if _held:
		_held = false
		_gait.resume()
	if _air >= 0.0:
		_air += delta
		var u: float = clampf(_air / _air_time, 0.0, 1.0)
		_who.global_position.y = _ground_y + _jump_power * 4.0 * u * (1.0 - u)
		if _air >= _air_time:
			_who.global_position.y = _ground_y
			_air = -1.0
			landed.emit(ground_point(), sqrt(2.0 * 9.8 * _jump_power))
			_prev_down[0] = _gait.foot_down(false)
			_prev_down[1] = _gait.foot_down(true)
		return
	_drive(delta)
	_report_feet()


func _drive(_delta: float) -> void:
	if speed <= 0.001:
		_routing = false
		if _gait.is_walking():
			_gait.idle()
		return
	if free_dir.length_squared() > 0.000001:
		_was_free = true
		_routing = false
		var d: Vector3 = free_dir
		d.y = 0.0
		d = d.normalized()
		var here: Vector3 = _who.global_position
		if bounds > 0.0:
			var flat: Vector2 = Vector2(here.x, here.z)
			if flat.length() > bounds:
				flat = flat.normalized() * bounds
				_who.global_position = Vector3(flat.x, here.y, flat.y)
				here = _who.global_position
		_gait.walk_to(here + d * 3.0, speed)
		return
	if _was_free:
		# The keys have been let go, so the route starts again from where the figure is
		# standing instead of snapping it back onto the old line.
		_was_free = false
		var facing: Vector3 = Vector3(sin(_who.rotation.y), 0.0, cos(_who.rotation.y))
		_from = Vector3(_who.global_position.x, _ground_y, _who.global_position.z)
		_to = _from + facing * 6.0
		_forward = true
		_routing = false
	if not _routing or not is_equal_approx(_issued_speed, speed):
		_issue()


func _issue() -> void:
	_routing = true
	_issued_speed = speed
	_gait.walk_to(_to if _forward else _from, speed)


func _on_arrived() -> void:
	if not _routing:
		return
	_forward = not _forward
	if speed > 0.001 and free_dir.length_squared() <= 0.000001:
		_issue()
	else:
		_routing = false


## A step lands when the gait puts a foot down (it reports it for both feet, heel first).
func _report_feet() -> void:
	for i: int in 2:
		var left: bool = i == 1
		var down: bool = _gait.foot_down(left)
		if down and not _prev_down[i]:
			var p: Vector3 = _gait.foot_position(left)
			foot_down.emit(Vector3(p.x, _ground_y, p.z), _who.rotation.y, left)
		_prev_down[i] = down


func _face(toward: Vector3) -> void:
	var d: Vector3 = toward - _who.position
	d.y = 0.0
	if d.length_squared() > 0.0001:
		_who.rotation.y = atan2(d.x, d.z)
