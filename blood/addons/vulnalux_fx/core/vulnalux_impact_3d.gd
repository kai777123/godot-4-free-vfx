class_name VulnaluxImpact3D
extends VulnaluxEffect3D
## The instant of a hit, in the rhythm of the sword pack's hits: a flash (near-white only at
## its heart, the palette's edge and halo round it, rays along the blow) that is mostly gone in
## 0.06 s, then a thin shock ring that races out for 0.35 s; bits of cloth and leather knocked
## loose that tumble, catch the light and settle on the floor; a puff of dust; sparks; and a
## light that lives only for the instant. Four bursts can be in the air at once (a burst of
## gunfire), no allocation. The free pack is bloodless, so bloodless_spark_count is the spark
## count that applies (spark_count is the full pack's, for armour hit while blood is on).
##
##   impact.burst(hit_point, blow_direction, 1.0, surface_normal)
##   impact.apply_look(VulnaluxImpact3D.Look.BULLET_PUFF)

## Ready-made settings (the impact_* presets): apply_look() sets the fields below.
enum Look { FLESH, METAL_SPARK, BULLET_PUFF, BLUNT_DUST }

const _SH_FLASH: String = "res://addons/vulnalux_fx/shaders/vulnalux_flash.gdshader"
const _SH_RING: String = "res://addons/vulnalux_fx/shaders/vulnalux_ring.gdshader"
const _SH_SPARKS: String = "res://addons/vulnalux_fx/shaders/vulnalux_sparks.gdshader"
const _SH_DEBRIS: String = "res://addons/vulnalux_fx/shaders/vulnalux_debris.gdshader"
## Bursts in the air at once.
const SLOTS: int = 4
const SPARKS_PER_SLOT: int = 24
const CHIP_MAX: int = 14
const DUST_MAX: int = 10

@export_group("Flash")
## Flash size (half the quad), metres.
@export_range(0.02, 2.0, 0.01, "or_greater") var size_m: float = 0.22
## Seconds of the flash (most of it is gone by 0.06 s at 0.1).
@export_range(0.03, 0.5, 0.005) var life_seconds: float = 0.1
## Thin rays thrown along the blow (0 = a round flash).
@export_range(0.0, 1.0, 0.01) var rays: float = 1.0
@export_group("Ring")
## Final radius of the shock ring, metres (0 = no ring).
@export_range(0.0, 3.0, 0.01, "or_greater") var ring_size_m: float = 0.32
@export_range(0.001, 0.2, 0.001) var ring_width_m: float = 0.012
@export_range(0.05, 1.5, 0.01) var ring_seconds: float = 0.35
@export_range(0.0, 3.0, 0.01) var ring_strength: float = 0.75
@export_group("Debris")
## Bits of cloth and leather per hit at strength 1.
@export_range(0, 14) var chip_count: int = 8
@export_range(0.003, 0.08, 0.001) var chip_size_m: float = 0.018
@export_range(0.0, 10.0, 0.1) var chip_speed: float = 2.0
@export var chip_color_a: Color = Color(0.16, 0.18, 0.22)
@export var chip_color_b: Color = Color(0.2, 0.11, 0.055)
@export var chip_color_c: Color = Color(0.5, 0.46, 0.4)
@export_range(0, 10) var dust_count: int = 3
@export_range(0.01, 0.5, 0.005) var dust_size_m: float = 0.09
@export_range(0.0, 4.0, 0.05) var dust_speed: float = 0.7
@export var dust_color: Color = Color(0.42, 0.38, 0.33)
@export_group("Sparks")
## Sparks per hit while blood is on (armour, a metal hit).
@export_range(0, 24) var spark_count: int = 0
## Sparks per hit when bloodless (they take the place of the blood).
@export_range(0, 24) var bloodless_spark_count: int = 14
@export_range(0.5, 20.0, 0.1) var spark_speed: float = 6.0
## World height of the floor the debris settles on.
@export var floor_height: float = 0.0
@export_group("Light")
## Light at its peak (before light_strength); it lives only for the instant of the hit.
@export_range(0.0, 8.0, 0.01, "or_greater") var light_energy: float = 0.45
@export_range(0.1, 10.0, 0.1) var light_range_m: float = 1.0

var _slots: VulnaluxBurstSlots
var _flash_mat: ShaderMaterial
var _ring_mat: ShaderMaterial
var _spark_mat: ShaderMaterial
var _debris_mat: ShaderMaterial
var _light: OmniLight3D
var _t_hit: float = -100.0
var _hits: int = 0
# The flash and the ring keep their own b / c (size, life); a comes from _slots.
var _flash_b: PackedVector4Array = _empty8()
var _flash_c: PackedVector4Array = _empty8()
var _ring_b: PackedVector4Array = _empty8()
var _ring_c: PackedVector4Array = _empty8()


func _ready() -> void:
	super._ready()
	_slots = VulnaluxBurstSlots.new(SLOTS)
	_flash_mat = _layer("VulnaluxImpactFlash", _SH_FLASH, SLOTS)
	_ring_mat = _layer("VulnaluxImpactRing", _SH_RING, SLOTS)
	_spark_mat = _layer("VulnaluxImpactSparks", _SH_SPARKS, SLOTS * SPARKS_PER_SLOT)
	_debris_mat = _layer("VulnaluxImpactDebris", _SH_DEBRIS, SLOTS * (CHIP_MAX + DUST_MAX))
	_flash_mat.set_shader_parameter("seed", float(_effective_seed % 97) * 0.71)
	_ring_mat.set_shader_parameter("seed", float(_effective_seed % 89) * 0.53)
	_light = _make_light()
	if _light:
		_light.top_level = true
	_push_all()


func _layer(layer_name: String, shader: String, quads: int) -> ShaderMaterial:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = layer_name
	mi.mesh = VulnaluxMeshes.batch(quads, _effective_seed)
	mi.top_level = true
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-500.0, -500.0, -500.0), Vector3(1000.0, 1000.0, 1000.0))
	var mat: ShaderMaterial = _make_material(shader)
	mi.material_override = mat
	add_child(mi, false, Node.INTERNAL_MODE_BACK)
	mi.global_transform = Transform3D.IDENTITY
	return mat


## The settings of one of the ready-made looks (what the impact_* presets hold).
func apply_look(look: Look) -> void:
	match look:
		Look.METAL_SPARK:
			size_m = 0.22
			life_seconds = 0.09
			rays = 1.0
			ring_size_m = 0.3
			ring_width_m = 0.01
			ring_seconds = 0.3
			ring_strength = 0.8
			chip_count = 0
			dust_count = 2
			spark_count = 18
			bloodless_spark_count = 22
			spark_speed = 8.0
			light_energy = 0.7
		Look.BULLET_PUFF:
			size_m = 0.15
			life_seconds = 0.07
			rays = 0.6
			ring_size_m = 0.18
			ring_width_m = 0.008
			ring_seconds = 0.25
			ring_strength = 0.9
			chip_count = 6
			chip_size_m = 0.012
			chip_speed = 3.0
			dust_count = 5
			dust_size_m = 0.07
			dust_speed = 1.1
			spark_count = 0
			bloodless_spark_count = 8
			spark_speed = 7.0
			light_energy = 0.35
		Look.BLUNT_DUST:
			size_m = 0.28
			life_seconds = 0.12
			rays = 0.3
			ring_size_m = 0.42
			ring_width_m = 0.025
			ring_seconds = 0.4
			ring_strength = 0.55
			chip_count = 4
			chip_size_m = 0.02
			chip_speed = 1.6
			dust_count = 9
			dust_size_m = 0.13
			dust_speed = 1.0
			spark_count = 0
			bloodless_spark_count = 8
			spark_speed = 4.5
			light_energy = 0.4
		_:
			size_m = 0.22
			life_seconds = 0.1
			rays = 1.0
			ring_size_m = 0.32
			ring_width_m = 0.012
			ring_seconds = 0.35
			ring_strength = 0.75
			chip_count = 8
			chip_size_m = 0.018
			chip_speed = 2.0
			dust_count = 3
			dust_size_m = 0.09
			dust_speed = 0.7
			spark_count = 0
			bloodless_spark_count = 14
			spark_speed = 6.0
			light_energy = 0.45


## One hit at `world_point`: `dir` is the blow (a slash's sweep, a bullet's path), `normal` the
## surface that was hit (zero = facing back along the blow). Returns the slot it took.
func burst(world_point: Vector3, dir: Vector3 = Vector3.RIGHT, strength: float = 1.0, normal: Vector3 = Vector3.ZERO) -> int:
	if _slots == null:
		return -1
	var d: Vector3 = dir.normalized() if dir.length_squared() > 0.000001 else Vector3.RIGHT
	var n: Vector3 = normal.normalized() if normal.length_squared() > 0.000001 else -d
	var s: float = clampf(strength, 0.2, 2.0)
	var ws: float = world_scale()
	var p4: Vector4 = Vector4(world_point.x, world_point.y, world_point.z, _t)
	# One slot index for every layer; sparks and debris read b / c as they are.
	var k: int = _slots.put(p4, Vector4(n.x, n.y, n.z, s), Vector4(d.x, d.y, d.z, 0.0))
	_flash_b[k] = Vector4(d.x, d.y, d.z, size_m * clampf(s, 0.4, 2.0) * ws)
	_flash_c[k] = Vector4(life_seconds, rays, 1.0, 0.0)
	_ring_b[k] = Vector4(n.x, n.y, n.z, ring_size_m * clampf(s, 0.5, 1.6) * ws)
	_ring_c[k] = Vector4(ring_seconds, ring_width_m * ws, ring_strength, 0.02)
	_t_hit = _t
	_hits += 1
	if _light:
		# Step 7 (blind check: the hit lit the whole white upper body): weaker and shorter (0.45 /
		# 1.0 m, was 0.7 / 1.8 m), still held off the surface so it never makes a hot spot.
		_light.global_position = world_point + n * 0.12 * ws
	_push_all()
	return k


static func _empty8() -> PackedVector4Array:
	var a: PackedVector4Array = PackedVector4Array()
	a.resize(8)
	return a


func _push_all() -> void:
	if _slots == null:
		return
	var b: bool = is_blood()
	var ws: float = world_scale()
	for m: ShaderMaterial in [_flash_mat, _ring_mat]:
		m.set_shader_parameter("s_a", _slots.a)
		m.set_shader_parameter("slots", SLOTS)
	_flash_mat.set_shader_parameter("s_b", _flash_b)
	_flash_mat.set_shader_parameter("s_c", _flash_c)
	_ring_mat.set_shader_parameter("s_b", _ring_b)
	_ring_mat.set_shader_parameter("s_c", _ring_c)
	_slots.push(_spark_mat)
	_spark_mat.set_shader_parameter("per_slot", SPARKS_PER_SLOT)
	_spark_mat.set_shader_parameter("count", spark_count if b else bloodless_spark_count)
	_spark_mat.set_shader_parameter("speed_min", spark_speed * 0.35 * ws)
	_spark_mat.set_shader_parameter("speed_max", spark_speed * ws)
	_spark_mat.set_shader_parameter("width", 0.009 * ws)
	_spark_mat.set_shader_parameter("floor_y", floor_height)
	_slots.push(_debris_mat)
	_debris_mat.set_shader_parameter("per_slot", CHIP_MAX + DUST_MAX)
	_debris_mat.set_shader_parameter("chip_max", CHIP_MAX)
	_debris_mat.set_shader_parameter("chip_n", chip_count)
	_debris_mat.set_shader_parameter("dust_n", dust_count)
	_debris_mat.set_shader_parameter("chip_size", chip_size_m * ws)
	_debris_mat.set_shader_parameter("chip_speed", chip_speed * ws)
	_debris_mat.set_shader_parameter("dust_size", dust_size_m * ws)
	_debris_mat.set_shader_parameter("dust_speed", dust_speed * ws)
	_debris_mat.set_shader_parameter("floor_y", floor_height)
	_debris_mat.set_shader_parameter("chip_a", chip_color_a)
	_debris_mat.set_shader_parameter("chip_b", chip_color_b)
	_debris_mat.set_shader_parameter("chip_c", chip_color_c)
	_debris_mat.set_shader_parameter("dust_col", dust_color)


func _apply_palette() -> void:
	super._apply_palette()
	_push_all()


func _tick(_delta: float) -> void:
	if _light == null:
		return
	var age: float = _t - _t_hit
	if age < 0.0 or age > 0.22:
		_drive_light(_light, 0.0, light_range_m)
		return
	# Only the instant: up in a frame, half gone in 0.03 s.
	var env: float = clampf(age / 0.015, 0.0, 1.0) * exp(-age / 0.045)
	_drive_light(_light, light_energy * env, light_range_m)


## Hits so far (since the last reset).
func hit_count() -> int:
	return _hits


## Bursts whose debris is still in the air or on the floor.
func live_bursts() -> int:
	return 0 if _slots == null else _slots.live(_t, 1.5)


func reset() -> void:
	_t_hit = -100.0
	_hits = 0
	if _slots == null:
		return
	_slots.clear()
	for k in 8:
		_flash_b[k] = Vector4()
		_flash_c[k] = Vector4()
		_ring_b[k] = Vector4()
		_ring_c[k] = Vector4()
	_push_all()
	if _light:
		_drive_light(_light, 0.0, light_range_m)


func trigger() -> void:
	burst(global_position, global_basis.x, 1.0, global_basis.z)
