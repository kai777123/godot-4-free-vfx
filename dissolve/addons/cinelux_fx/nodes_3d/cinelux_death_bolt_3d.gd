@tool
@icon("res://addons/cinelux_fx/icons/bolt.svg")
class_name CineluxDeathBolt3D
extends CineluxEffect3D
## Projectile VFX (Lite version): the ash curse bolt. Flies toward a target and bursts into embers on impact.
## The full pack adds the petrify, acid and void styles, and a bolt can start a dissolve on what it hits.

signal hit(position: Vector3, normal: Vector3)

enum Style { ASH_BOLT }

const BOLT_SHADER: Shader = preload("res://addons/cinelux_fx/shaders/cinelux_bolt.gdshader")
const RIBBON_SHADER: Shader = preload("res://addons/cinelux_fx/shaders/cinelux_ribbon.gdshader")
const EMBERS_SHADER: Shader = preload("res://addons/cinelux_fx/shaders/cinelux_embers.gdshader")

@export var style: Style = Style.ASH_BOLT:
	set(value):
		style = value
		_palette_dirty = true
		_rebuild_queued = true

@export_group("Flight & Targeting")
@export_range(1.0, 50.0, 0.5) var speed: float = _default(&"speed", 16.0)
@export_range(1.0, 100.0, 0.5) var max_distance: float = _default(&"max_distance", 30.0)
@export var target_node: NodePath = NodePath("")
@export var target_position: Vector3 = Vector3.ZERO

var _bolt_mat: ShaderMaterial
var _tail_mat: ShaderMaterial
var _impact_mat: ShaderMaterial
var _smoke_mat: ShaderMaterial

var _flight_dir: Vector3 = Vector3.FORWARD
var _distance_traveled: float = 0.0
var _has_hit: bool = false
var _hit_time: float = -1.0


func _class_defaults() -> Dictionary:
	return {
		&"speed": 16.0,
		&"max_distance": 30.0,
		&"fade_time": 0.4,
		&"light_energy": 2.8,
		&"light_range": 5.5,
	}


func is_one_shot() -> bool:
	return true


func get_duration() -> float:
	return (max_distance / maxf(speed, 0.001)) + 0.8


func fire(dir: Vector3) -> void:
	_flight_dir = dir.normalized() if dir.length_squared() > 0.001 else Vector3.FORWARD
	_distance_traveled = 0.0
	_has_hit = false
	_hit_time = -1.0
	trigger()


func fire_at(target_pos: Vector3) -> void:
	target_position = target_pos
	var diff: Vector3 = target_pos - global_position
	fire(diff)


func _build() -> void:
	# Layer 1: Bolt head core
	var sm: SphereMesh = SphereMesh.new()
	sm.radius = 0.1
	sm.height = 0.36
	_bolt_mat = make_layer(BOLT_SHADER, sm, 2)

	# Layer 2: the tail, four close ribbons behind the head: a 0.6 m streak, white at the core
	# and the palette's glow at the edges (smooth 36 segments)
	var strips: ArrayMesh = CineluxMeshes.strips(4, 36)
	_tail_mat = make_layer(RIBBON_SHADER, strips, 1)

	# Layer 3: Flight sparks & Impact burst
	var embers: ArrayMesh = CineluxMeshes.quads(64)
	_impact_mat = make_layer(EMBERS_SHADER, embers, 3)

	# Layer 4: a small grey puff of smoke that climbs from where the bolt landed
	var puff: ArrayMesh = CineluxMeshes.strips(3, 36)
	_smoke_mat = make_layer(RIBBON_SHADER, puff, 2)


func _tick(delta: float) -> void:
	if not _has_hit:
		var step: float = speed * delta
		_distance_traveled += step
		position += _flight_dir * step

		if _distance_traveled >= max_distance:
			_trigger_hit(global_position, -_flight_dir)

		if not target_position.is_zero_approx():
			var to_target: Vector3 = target_position - global_position
			if to_target.length() <= step * 1.5:
				_trigger_hit(target_position, -_flight_dir)

	if _bolt_mat:
		set_layer_enabled(_bolt_mat, not _has_hit)
		if not _has_hit:
			_bolt_mat.set_shader_parameter("flight_dir", _flight_dir)
			_bolt_mat.set_shader_parameter("style", int(style))
			_bolt_mat.set_shader_parameter("level", _level)

	if _tail_mat:
		set_layer_enabled(_tail_mat, not _has_hit)
		if not _has_hit:
			_tail_mat.set_shader_parameter("ribbon_axis", -_flight_dir)
			_tail_mat.set_shader_parameter("helix_radius", 0.045)
			_tail_mat.set_shader_parameter("helix_speed", 14.0)
			_tail_mat.set_shader_parameter("ribbon_length", 0.6)
			_tail_mat.set_shader_parameter("width_taper", 0.13)
			_tail_mat.set_shader_parameter("core_white", 0.6)
			_tail_mat.set_shader_parameter("level", _level)

	if _smoke_mat:
		set_layer_enabled(_smoke_mat, _has_hit)
		if _has_hit:
			var puff_age: float = maxf(_time - _hit_time, 0.0)
			var puff_level: float = clampf(1.0 - puff_age / 1.1, 0.0, 1.0) * smoothstep(0.0, 0.08, puff_age)
			_smoke_mat.set_shader_parameter("smoke_mode", 1)
			_smoke_mat.set_shader_parameter("ribbon_axis", Vector3.UP)
			_smoke_mat.set_shader_parameter("helix_radius", 0.12)
			_smoke_mat.set_shader_parameter("helix_speed", 0.8)
			_smoke_mat.set_shader_parameter("ribbon_length", 0.35 + puff_age * 0.6)
			_smoke_mat.set_shader_parameter("width_taper", 0.1)
			# The fade goes through set_layer_level: a "level" written here was overwritten by
			# _push_common, so the puff kept climbing at full strength until the bolt was done
			# (a pale column standing over every hit, 2026-10-31).
			set_layer_level(_smoke_mat, puff_level)
			if puff_level <= 0.0:
				set_layer_enabled(_smoke_mat, false)

	if _impact_mat:
		set_layer_enabled(_impact_mat, true)
		if _has_hit:
			_impact_mat.set_shader_parameter("burst_age", maxf(_time - _hit_time, 0.0))
			_impact_mat.set_shader_parameter("lifetime", 0.9)
			_impact_mat.set_shader_parameter("burst_speed", 5.0)
			_impact_mat.set_shader_parameter("spawn_radius", 0.45)
			_impact_mat.set_shader_parameter("ember_size", 0.065)
		else:
			_impact_mat.set_shader_parameter("burst_age", fmod(_time, 0.45))
			_impact_mat.set_shader_parameter("lifetime", 0.45)
			_impact_mat.set_shader_parameter("burst_speed", 1.8)
			_impact_mat.set_shader_parameter("spawn_radius", 0.25)
			_impact_mat.set_shader_parameter("ember_size", 0.038)
		_impact_mat.set_shader_parameter("level", _level)


func _trigger_hit(pos: Vector3, normal: Vector3) -> void:
	if _has_hit:
		return
	_has_hit = true
	_hit_time = _time
	hit.emit(pos, normal)

