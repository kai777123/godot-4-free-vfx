@tool
@icon("res://addons/terralux_fx/icons/fissure.svg")
class_name TerraluxFissure3D
extends TerraluxEffect3D
## A fissure: the ground tears open along a line and the rip runs from one point to
## another, lifting its lips as it goes.
##
##   fissure.rip(Vector3(-4, 0, 0), Vector3(4, 0, 2))      # two points in world space
##   fissure.rip(from, to, 14.0)                           # a fast one
##   fissure.rip_along(Vector3.FORWARD)                    # from the node, its own length
##
## Four layers, one material each:
##
## | layer | what it is | mesh |
## |---|---|---|
## | rip  | the floor splitting, a ribbon lying on the ground | ground_strips |
## | dust | soil thrown up along the line, as the tip passes | quads |
## | lips | the rock edges standing up beside the rip, **lit and casting shadows** | shards |
## | grit | clods thrown sideways off the crack | chips |
##
## The rip is one hit slot, not a chain of them: the hit carries where the line starts
## (position), which way it runs (`yaw`) and how long it is (`size`), and all four layers
## read the same three numbers. That is why a fissure costs four draw calls however long
## it is, and why `max_concurrent` rips can be open at once.
##
## Everything a hit hands to a shader as a direction goes through `yaw_for()`: the frame
## the include builds (`tx_basis`) is turned 90 degrees against `ground_basis()`, so a
## direction measured in the wrong one puts the rip across the floor instead of along it.
##
## The floor is a plane, never a raycast: `surface_normal` tilts the whole rip on a
## hillside. See TerraluxEffect3D's class note.

const SH_FISSURE: Shader = preload("res://addons/terralux_fx/shaders/terralux_fissure.gdshader")
const SH_DUST: Shader = preload("res://addons/terralux_fx/shaders/terralux_dust.gdshader")
const SH_SHARDS: Shader = preload("res://addons/terralux_fx/shaders/terralux_shards.gdshader")
const SH_GRIT: Shader = preload("res://addons/terralux_fx/shaders/terralux_grit.gdshader")

## Segments along one rip ribbon. The centre line wobbles in the vertex shader, so this is
## how finely the ribbon can follow its own crack: at 12 the kinks come out as corners.
const RIP_SEGMENTS: int = 28

## Length of a rip in metres when `rip()` is not given two points, before node scale.
@export_range(0.5, 60.0, 0.1, "or_greater") var length: float = _default(&"length", 8.0):
	set(value):
		length = maxf(value, 0.1)
## Half width of the open groove in metres. The ribbon it is drawn in is wider.
@export_range(0.02, 3.0, 0.01, "or_greater") var width: float = _default(&"width", 0.4)
## Metres per second the tip travels. `rip()` can override it per call.
@export_range(0.5, 60.0, 0.1, "or_greater") var speed: float = _default(&"speed", 7.0)
## Seconds the rip stays before it fades. 0 heals the floor as soon as the dust is gone.
@export_range(0.0, 60.0, 0.05, "or_greater") var linger: float = _default(&"linger", 6.0)
## Seconds the fade at the end of `linger` takes.
@export_range(0.05, 10.0, 0.05, "or_greater") var fade_out: float = _default(&"fade_out", 1.4)

@export_group("Rip")
## How far the crack wanders off the straight line between the two points, in metres.
## 0 is a ruled line, which is the one thing a fissure must not look like.
@export_range(0.0, 4.0, 0.01) var wobble: float = _default(&"wobble", 0.5)
## Side cracks leaving the rip. 0 turns them off.
@export_range(0.0, 1.0, 0.01) var branch: float = _default(&"branch", 1.0)
## Multiplies each ground's own crack depth (how much darker the groove is).
@export_range(0.0, 2.0, 0.01) var depth_tint: float = _default(&"depth_tint", 1.2)
## Thrown soil lying on the floor beside the rip.
@export_range(0.0, 2.0, 0.01) var film: float = _default(&"film", 1.0)
## Light out of the open rip. **0 by default: soil does not glow.**
@export_range(0.0, 8.0, 0.01) var glow_core: float = _default(&"glow_core", 0.0)

@export_group("Lips")
## Rock pieces standing up along the rip, per fissure. 0 turns the layer off.
@export_range(0, 32, 1) var lip_count: int = _default(&"lip_count", 12):
	set(value):
		lip_count = clampi(value, 0, 32)
		rebuild()
## How high a lip piece comes up, in metres.
@export_range(0.02, 4.0, 0.01, "or_greater") var lip_height: float = _default(&"lip_height", 0.42)
## Seconds a lip takes to come up once the tip has passed it.
@export_range(0.02, 3.0, 0.01) var lip_rise: float = _default(&"lip_rise", 0.26)
## Radians of lean away from the rip.
@export_range(0.0, 1.4, 0.01) var lip_tilt: float = _default(&"lip_tilt", 0.38)
## Let the lips cast shadows. On by default: the contact shadow is what stops a lifted
## edge looking like a card lying on the floor (PASS.md S4).
@export var lip_shadows: bool = _default(&"lip_shadows", true):
	set(value):
		lip_shadows = value
		_shadow_dirty = true

@export_group("Dust")
## Puffs along the line, per fissure. 0 turns the layer off.
@export_range(0, 32, 1) var dust_count: int = _default(&"dust_count", 15):
	set(value):
		dust_count = clampi(value, 0, 32)
		rebuild()
## Multiplies every ground's own dust amount.
@export_range(0.0, 3.0, 0.01) var dust_amount: float = _default(&"dust_amount", 1.0)
## Seconds a puff lasts, before the ground's own dust_life.
@export_range(0.1, 10.0, 0.05) var dust_life: float = _default(&"dust_life", 1.2)
## How solid one puff of dust is. Low on purpose: overlapping quads add up.
@export_range(0.0, 2.0, 0.01) var dust_opacity: float = _default(&"dust_opacity", 0.42)
## How high the dust climbs off the rip, in metres.
@export_range(0.0, 10.0, 0.05, "or_greater") var dust_rise: float = _default(&"dust_rise", 0.75)

@export_group("Grit")
## Clods thrown off the crack, per fissure. 0 turns the layer off.
@export_range(0, 32, 1) var grit_count: int = _default(&"grit_count", 10):
	set(value):
		grit_count = clampi(value, 0, 32)
		rebuild()
## Longest edge of a piece in metres.
@export_range(0.01, 1.0, 0.005, "or_greater") var grit_size: float = _default(&"grit_size", 0.12)
## Metres per second a piece leaves at.
@export_range(0.0, 30.0, 0.1, "or_greater") var grit_speed: float = _default(&"grit_speed", 3.4)
## Seconds a piece lives.
@export_range(0.05, 8.0, 0.01) var grit_life: float = _default(&"grit_life", 1.4)

## Emitted for every rip, with the hit slot it went into.
signal ripped(slot: int)

var _rip: ShaderMaterial
var _dust: ShaderMaterial
var _lips: ShaderMaterial
var _grit: ShaderMaterial
var _rips: int = 0
var _last_slot: int = -1
var _built_slots: int = 0
var _built_lips: int = 0
var _built_dust: int = 0
var _built_grit: int = 0
var _built_style: int = -1
var _shadow_dirty: bool = true
# One pending rip, written by rip() and read by _on_trigger(), so a rip allocates nothing.
var _p_from: Vector3 = Vector3.ZERO
var _p_dir: Vector3 = Vector3.FORWARD
var _p_len: float = 0.0
var _p_speed: float = 0.0
var _has_pending: bool = false
var _end_time: float = -1.0
var _end_clock: float = 0.0
# The travel time of the longest rip that is still open, so get_duration() covers a rip
# that was asked for twice as long as `length`.
var _travel: float = 0.0


func _class_defaults() -> Dictionary:
	return {
		&"amount": 1.0,
		&"time_scale": 1.0,
		&"autoplay": true,
		&"fade_time": 0.0,
		&"preview_interval": 3.6,
		&"max_concurrent": 4,
		&"surface": &"dirt",
		&"wind": Vector3.ZERO,
		&"light_enabled": false,
		&"light_energy": 1.2,
		&"light_range": 4.0,
		&"length": 8.0,
		&"width": 0.4,
		&"speed": 7.0,
		&"linger": 6.0,
		&"fade_out": 1.4,
		&"wobble": 0.5,
		&"branch": 1.0,
		&"depth_tint": 1.2,
		&"film": 1.0,
		&"glow_core": 0.0,
		&"lip_count": 12,
		&"lip_height": 0.42,
		&"lip_rise": 0.26,
		&"lip_tilt": 0.38,
		&"lip_shadows": true,
		&"dust_count": 15,
		&"dust_amount": 1.0,
		&"dust_life": 1.2,
		&"dust_opacity": 0.42,
		&"dust_rise": 0.75,
		&"grit_count": 10,
		&"grit_size": 0.12,
		&"grit_speed": 3.4,
		&"grit_life": 1.4,
	}


func is_one_shot() -> bool:
	return true


func get_duration() -> float:
	if _end_time < 0.0:
		return _rip_length(surface_value("duration", 2.2), length / maxf(speed, 0.01))
	var t0: float = get_time() - maxf(get_age(), 0.0)
	return maxf(_end_time - t0, 0.05)


## Seconds a rip that takes `travel` seconds to run its length needs from start to gone.
func _rip_length(row_duration: float, travel: float) -> float:
	var dust: float = maxf(dust_life * 1.4, row_duration)
	var scar: float = linger + fade_out
	return travel + maxf(maxf(dust, scar), grit_life * 1.3) + 0.1


func _extent() -> Vector3:
	var r: float = length * 1.15 + grit_speed * 0.4
	return Vector3(r, maxf(dust_rise * 2.0, 2.0), r)


# ---------------------------------------------------------------- API

## Tears the floor open from `from` to `to`, both in world space. `p_speed` 0 uses the
## node's own `speed`. The two points are dropped onto the floor plane, so a rip asked for
## between two points in the air still runs along the ground. Returns the hit slot.
func rip(from: Vector3, to: Vector3, p_speed: float = 0.0) -> int:
	var a: Vector3 = project_to_ground(from)
	var b: Vector3 = project_to_ground(to)
	var d: Vector3 = b - a
	_p_from = a
	_p_len = d.length()
	_p_dir = d / maxf(_p_len, 0.0001) if _p_len > 0.0001 else ground_basis().z
	_p_speed = p_speed
	_has_pending = true
	trigger()
	return _last_slot


## Tears the floor open from the node, `p_length` metres along `dir` (0 = the node's own
## `length`). The short form for a trap or a scripted quake.
func rip_along(dir: Vector3, p_length: float = 0.0, p_speed: float = 0.0) -> int:
	var l: float = p_length if p_length > 0.0 else length * world_scale()
	var d: Vector3 = dir if dir.length_squared() > 0.000001 else ground_basis().z
	var start: Vector3 = ground_point()
	return rip(start, start + d.normalized() * l, p_speed)


## Tears the floor along a Path3D: the first point of the curve to the last one, in the
## path's own space. SPEC.md's "a Path or two points" - the curve is only read for its
## ends, because the rip itself is one straight line with a wobble.
func rip_path(path: Path3D, p_speed: float = 0.0) -> int:
	if path == null or path.curve == null or path.curve.point_count < 2:
		push_warning("TerraluxFissure3D.rip_path: the path has no curve with two points")
		return -1
	var n: int = path.curve.point_count
	var a: Vector3 = path.to_global(path.curve.get_point_position(0))
	var b: Vector3 = path.to_global(path.curve.get_point_position(n - 1))
	return rip(a, b, p_speed)


## Closes every open rip now, without stopping the node: the floor is whole again.
func clear() -> void:
	hits().clear()
	_end_time = -1.0


## Rips this node has shown since the last reset().
func get_rip_count() -> int:
	return _rips


func get_last_slot() -> int:
	return _last_slot


## Slots holding a rip that is still being drawn.
func get_live_count() -> int:
	return hits().live_count()


# ---------------------------------------------------------------- internals

func _on_trigger() -> void:
	if not _has_pending:
		# A bare trigger() (the editor preview, Terralux.play) rips forward from the node.
		_p_from = ground_point()
		_p_dir = ground_basis().z
		_p_len = length * world_scale()
		_p_speed = 0.0
	_has_pending = false
	var nrm: Vector3 = ground_normal()
	var full: float = maxf(length * world_scale(), 0.0001)
	var len_m: float = _p_len if _p_len > 0.0001 else full
	# The hit's size is the rip's length as a multiple of the node's own: every layer
	# multiplies `line_len` by it, so one uniform serves rips of different lengths.
	var size: float = len_m / full
	var yaw: float = yaw_for(_p_dir, nrm)
	var sid: float = float(surface_index())
	var slot: int = hits().push(_p_from, nrm, get_time(), 1.0, yaw, size, sid, 0.0)
	_last_slot = slot
	_rips += 1
	var travel: float = len_m / maxf(_p_speed if _p_speed > 0.0 else speed, 0.01)
	_travel = maxf(_travel, travel)
	var until: float = get_time() + _rip_length(surface_value("duration", 2.2), travel)
	_end_time = maxf(_end_time, until) if _end_time >= 0.0 else until
	_end_clock = get_time()
	ripped.emit(slot)


func _on_reset() -> void:
	_rips = 0
	_last_slot = -1
	_has_pending = false
	_end_time = -1.0
	_end_clock = 0.0
	_travel = 0.0
	_shadow_dirty = true


func _lip_total() -> int:
	return count_for(lip_count) if lip_count > 0 else 0


func _dust_total() -> int:
	return count_for(dust_count) if dust_count > 0 else 0


func _grit_total() -> int:
	return count_for(grit_count) if grit_count > 0 else 0


## 0 wedge, 1 flat plate, 2 rounded clod, 3 none: the ground decides what a lip is made
## of, which is why a change to it rebuilds the layer.
func _lip_style() -> int:
	return int(roundf(surface_value("shard_style", 0.0)))


func _build() -> void:
	_built_slots = max_concurrent
	_built_lips = _lip_total()
	_built_dust = _dust_total()
	_built_grit = _grit_total()
	_built_style = _lip_style()
	_rip = null
	_dust = null
	_lips = null
	_grit = null
	_rip = make_layer(SH_FISSURE,
		TerraluxMeshes.ground_strips(_built_slots, RIP_SEGMENTS), 0, true)
	if _built_dust > 0:
		_dust = make_layer(SH_DUST, TerraluxMeshes.quads(_built_slots * _built_dust), -1)
	if _built_lips > 0 and _built_style < 3:
		var n: int = _built_slots * _built_lips
		var mesh: ArrayMesh = TerraluxMeshes.shards(n, seed_value)
		if _built_style == 1:
			mesh = TerraluxMeshes.plates(n, seed_value)
		elif _built_style == 2:
			mesh = TerraluxMeshes.chips(n, seed_value)
		_lips = make_layer(SH_SHARDS, mesh, 2)
		set_layer_shadow(_lips, lip_shadows)
	if _built_grit > 0:
		_grit = make_layer(SH_GRIT,
			TerraluxMeshes.chips(_built_slots * _built_grit, seed_value + 29), 2)
	_shadow_dirty = true


func _tick(_delta: float) -> void:
	if _built_slots != max_concurrent or _built_lips != _lip_total() \
			or _built_dust != _dust_total() or _built_grit != _grit_total() \
			or _built_style != _lip_style():
		rebuild()
		return
	if _shadow_dirty and _lips != null:
		_shadow_dirty = false
		set_layer_shadow(_lips, lip_shadows)
	var s: float = world_scale()
	var len_m: float = length * s
	var w: float = width * s
	var sp: float = speed * s
	if get_time() < _end_clock - 1000.0 and _end_time >= 0.0:
		_end_time -= 3600.0
	_end_clock = get_time()
	if _rip != null:
		_rip.set_shader_parameter("line_len", len_m)
		# The ribbon has to be wide enough to hold the wobble, the lip and the thrown
		# soil, or the floor gets a straight edge drawn across it where the mesh ends.
		_rip.set_shader_parameter("band_width", w * 6.0 + wobble * s * 2.6 + 0.4 * s)
		_rip.set_shader_parameter("line_speed", sp)
		_rip.set_shader_parameter("rip_width", w)
		_rip.set_shader_parameter("rip_wobble", wobble * s)
		_rip.set_shader_parameter("rip_branch", branch)
		_rip.set_shader_parameter("depth_tint", depth_tint)
		_rip.set_shader_parameter("film", film)
		_rip.set_shader_parameter("linger", linger)
		_rip.set_shader_parameter("fade_out", fade_out)
		_rip.set_shader_parameter("glow", glow_core)
	if _dust != null:
		_dust.set_shader_parameter("per_hit", _built_dust)
		_dust.set_shader_parameter("line_len", len_m)
		_dust.set_shader_parameter("line_width", w * 1.6)
		_dust.set_shader_parameter("line_speed", sp)
		_dust.set_shader_parameter("start_radius", 0.0)
		_dust.set_shader_parameter("spread", w * 3.4)
		_dust.set_shader_parameter("rise", dust_rise * s)
		_dust.set_shader_parameter("flatten", 0.72)
		_dust.set_shader_parameter("puff_size", maxf(w * 2.6, 0.35 * s))
		_dust.set_shader_parameter("grow", 2.1)
		_dust.set_shader_parameter("life", dust_life)
		_dust.set_shader_parameter("peak_at", 0.26)
		_dust.set_shader_parameter("density", dust_amount)
		_dust.set_shader_parameter("soft_metres", 0.4 * s)
		_dust.set_shader_parameter("opacity", dust_opacity)
	if _lips != null:
		_lips.set_shader_parameter("per_hit", _built_lips)
		_lips.set_shader_parameter("line_len", len_m)
		_lips.set_shader_parameter("line_width", w * 1.5)
		_lips.set_shader_parameter("line_speed", sp)
		_lips.set_shader_parameter("radius", len_m)
		_lips.set_shader_parameter("shard_size", lip_height * s)
		_lips.set_shader_parameter("rise_time", lip_rise)
		_lips.set_shader_parameter("tilt_spread", lip_tilt)
		_lips.set_shader_parameter("stout", 1.5)
		_lips.set_shader_parameter("linger", linger)
		_lips.set_shader_parameter("fade_out", fade_out)
	if _grit != null:
		_grit.set_shader_parameter("per_hit", _built_grit)
		_grit.set_shader_parameter("line_len", len_m)
		_grit.set_shader_parameter("line_speed", sp)
		_grit.set_shader_parameter("grit_size", grit_size * s)
		_grit.set_shader_parameter("speed", grit_speed * s)
		_grit.set_shader_parameter("up_bias", 0.8)
		_grit.set_shader_parameter("start_radius", 0.05)
		_grit.set_shader_parameter("radius", maxf(w * 8.0, 0.6 * s))
		_grit.set_shader_parameter("grit_life", grit_life)
		_grit.set_shader_parameter("spin", 6.0)
		_grit.set_shader_parameter("gravity_mul", 1.0)
	set_light_level(_light_now(), get_palette().light)


## Brightness of the optional light: it follows the tip of the newest rip while it runs.
## Off by default - soil does not glow - and only the ember presets switch it on.
func _light_now() -> float:
	if not light_enabled:
		return 0.0
	var ring: TerraluxMarks = hits()
	var best: float = 0.0
	var travel: float = maxf(_travel, 0.05)
	for i: int in ring.hard_cap:
		var a: Vector4 = ring.get_a(i)
		if a.w < -900.0:
			continue
		var age: float = get_time() - a.w
		if age < 0.0 or age > travel + 0.4:
			continue
		best = maxf(best, 1.0 - age / (travel + 0.4))
	return best * effective_amount()
