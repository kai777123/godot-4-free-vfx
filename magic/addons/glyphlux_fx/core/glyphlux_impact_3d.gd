@tool
@icon("res://addons/glyphlux_fx/icons/effect.svg")
class_name GlyphluxImpact3D
extends GlyphluxEffect3D
## A spell's impact on its own: a flash, an expanding ring and sparks flying off the surface.
## GlyphluxBolt3D carries the same flash built in; this is for hits that are not a bolt (a
## melee spell, a trap, a script).
##
##   var hit := GlyphluxImpact3D.new()
##   hit.school = Glyphlux.School.DARK
##   add_child(hit)
##   hit.burst(point, normal, 1.0)
##
## Layers: the flash and ring (camera-facing quad, glyphlux_bolt part 2), the floor quad (part 3:
## on a floor hit the ring lies flat on the ground and a scorch is left - a charred patch with a
## cooling ember rim and a burnt rune ring), streak sparks thrown off the surface that arc down
## under gravity, slower motes that drift up after them (glyphlux_particles), and a light pulse
## on the scene. Step 7c (blind audit m14): a 0.06 s white flash, then a thin sharp ring that
## races out and thins over ~0.35 s (it was a thick ring with a cross that read as a gun sight,
## hung for a second, and the floor cut it into a half-disc); sparks of uneven length cooling
## white -> colour -> deep; DARK throws a few orange embers. Textures: none. GPUParticles: none.

const _SHADER_FLASH: String = "res://addons/glyphlux_fx/shaders/glyphlux_bolt.gdshader"
const _SPARKS_HIGH: int = 64
const _MOTES_HIGH: int = 28
## A hit counts as a floor hit (ring flat on the ground, scorch) when its normal is this upright.
const _FLOOR_NORMAL_Y: float = 0.7
## Orange of the embers among DARK's sparks (concept 01).
const EMBER_COL: Color = Color(1.0, 0.42, 0.08, 1.0)

## Emitted when the burst has finished.
signal finished()

## Seconds the flash and ring last; the sparks, motes and scorch last a little longer.
@export_range(0.05, 3.0, 0.01) var duration: float = 0.35
## Size of the ring at full strength, in metres.
@export_range(0.1, 5.0, 0.01) var size: float = 0.8:
	set(value):
		size = value
		if _built:
			_rebuild_queued = true
## Brightness on top of the palette.
@export_range(0.1, 2.0, 0.01) var brightness: float = 0.9

var _clock: float = 0.0
var _t0: float = -1.0
var _strength: float = 1.0
var _normal: Vector3 = Vector3.UP
var _ground: bool = false
var _flash: MeshInstance3D
var _floor: MeshInstance3D
var _floor_mat: ShaderMaterial
var _sparks: MeshInstance3D
var _sparks_mat: ShaderMaterial
var _motes_mat: ShaderMaterial
var _light: OmniLight3D


## The outer step of the three-step heat ramp, as a multiplier on the palette's edge colour:
## DARK deep indigo, HOLY deep amber, ARCANE deep blue (it follows a custom palette's hue).
static func deep_shift(s: Glyphlux.School) -> Vector3:
	match s:
		Glyphlux.School.DARK:
			return Vector3(0.3, 0.26, 0.8)
		Glyphlux.School.HOLY:
			return Vector3(0.85, 0.5, 0.3)
	return Vector3(0.45, 0.42, 0.85)


## Bursts at `world_point`, sparks thrown off along `normal`, `strength` scaling size and spread.
func burst(world_point: Vector3, normal: Vector3 = Vector3.UP, strength: float = 1.0) -> void:
	if not _built:
		_build()
	global_position = world_point
	_normal = normal.normalized() if normal.length_squared() > 0.000001 else Vector3.UP
	_strength = maxf(strength, 0.05)
	_t0 = _clock
	_ground = _normal.y > _FLOOR_NORMAL_Y
	var k: float = clampf(size / 0.8, 0.4, 4.0) * _strength
	_set_parts_visible(true)
	if _flash:
		_flash.visible = true
		# On the floor the flash sits a little above it, or the ground cuts its lower half off.
		_flash.position = Vector3.ZERO
		if _ground and is_inside_tree():
			_flash.global_position = world_point + _normal * 0.14 * clampf(k, 0.5, 2.0)
	if _floor and _ground and is_inside_tree():
		var up: Vector3 = Vector3.FORWARD if absf(_normal.z) < 0.95 else Vector3.RIGHT
		_floor.global_transform = Transform3D(Basis.looking_at(-_normal, up), world_point + _normal * 0.012)
	if _floor_mat:
		_floor_mat.set_shader_parameter("seed", fmod(_clock * 13.7 + float(_effective_seed % 31), 6.28))


## trigger(): bursts where the node is, up.
func trigger() -> void:
	burst(global_position, Vector3.UP, 1.0)


func is_bursting() -> bool:
	return _t0 >= 0.0


func _build() -> void:
	_teardown()
	_flash = MeshInstance3D.new()
	_flash.name = "GlyphluxImpactFlash"
	# Camera-facing in the shader, which ignores the node's scale: the mesh carries the size.
	_flash.mesh = GlyphluxMeshes.quad(Vector2(size * 2.2, size * 2.2))
	_flash.custom_aabb = AABB(Vector3.ONE * -2.0, Vector3.ONE * 4.0)
	_flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fm: ShaderMaterial = _make_material(_SHADER_FLASH)
	fm.set_shader_parameter("part", 2)
	fm.render_priority = 2
	_flash.material_override = fm
	add_child(_flash)
	_layers.append(_flash)
	_flash.visible = false
	# The floor quad: lies on the ground on a floor hit (ring and scorch), hidden otherwise.
	_floor = MeshInstance3D.new()
	_floor.name = "GlyphluxImpactFloor"
	_floor.mesh = GlyphluxMeshes.quad(Vector2(size * 2.2, size * 2.2))
	_floor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_floor_mat = _make_material(_SHADER_FLASH)
	_floor_mat.set_shader_parameter("part", 3)
	_floor_mat.render_priority = 1
	_floor.material_override = _floor_mat
	add_child(_floor)
	_layers.append(_floor)
	var q: float = quality_factor()
	_sparks_mat = _add_particles("GlyphluxImpactSparks", GlyphluxMeshes.puffs(maxi(int(roundf(float(_SPARKS_HIGH) * q)), 8), _effective_seed), 3)
	var last: GeometryInstance3D = _layers[_layers.size() - 1]
	_sparks = last as MeshInstance3D
	_motes_mat = _add_particles("GlyphluxImpactMotes", GlyphluxMeshes.puffs(maxi(int(roundf(float(_MOTES_HIGH) * q)), 6), _effective_seed + 7), 3)
	_light = _make_light()
	_set_parts_visible(false)
	_built = true
	_palette_dirty = true
	_apply_palette()
	_push_uniforms()


func _set_parts_visible(on: bool) -> void:
	for mi: GeometryInstance3D in _layers:
		if is_instance_valid(mi) and mi != _flash:
			mi.visible = on and (mi != _floor or _ground)


func _process(delta: float) -> void:
	super._process(delta)
	if not _built:
		return
	_clock += delta
	if _t0 >= 0.0:
		var since: float = _clock - _t0
		if since >= duration and _flash:
			_flash.visible = false
		if since >= maxf(duration * 1.6, 1.2):
			_t0 = -1.0
			_set_parts_visible(false)
			finished.emit()
	_push_uniforms()


func reset() -> void:
	super.reset()
	_t0 = -1.0
	_flash = null
	_floor = null
	_floor_mat = null
	_sparks = null
	_sparks_mat = null
	_motes_mat = null
	_light = null


func _push_uniforms() -> void:
	var since: float = _clock - _t0 if _t0 >= 0.0 else 10.0
	var k: float = clampf(size / 0.8, 0.4, 4.0) * _strength
	var gain: float = Glyphlux.renderer_gain() * brightness
	var dark: bool = school == Glyphlux.School.DARK
	var deep: Vector3 = deep_shift(school)
	for mat: ShaderMaterial in _materials:
		if mat == null:
			continue
		mat.set_shader_parameter("sg_time", _clock)
		mat.set_shader_parameter("glow_gain", Glyphlux.renderer_gain_opaque() * brightness)
		mat.set_shader_parameter("deep_shift", deep)
		if mat == _sparks_mat or mat == _motes_mat:
			mat.set_shader_parameter("glow_gain", gain)
			mat.set_shader_parameter("mode", 1)
			mat.set_shader_parameter("shape", 0)
			mat.set_shader_parameter("age", since if _t0 >= 0.0 else -1.0)
			mat.set_shader_parameter("dir_mode", 0)
			mat.set_shader_parameter("ramp", 1.0)
			mat.set_shader_parameter("ember_frac", 0.1 if dark else 0.0)
			mat.set_shader_parameter("ember_col", EMBER_COL)
			# emit_dir is in the node's space: the node is not rotated to the normal, so undo its
			# own basis to get the world normal back.
			mat.set_shader_parameter("emit_dir", global_basis.inverse() * _normal if is_inside_tree() else _normal)
			mat.set_shader_parameter("origin", Vector3.ZERO)
			mat.set_shader_parameter("floor_y", -1.0e6)
			continue
		mat.set_shader_parameter("burst", clampf(since / maxf(duration, 0.01), 0.0, 1.0))
		mat.set_shader_parameter("dur", duration)
		mat.set_shader_parameter("age_s", since)
		mat.set_shader_parameter("ground", 1.0 if _ground else 0.0)
		mat.set_shader_parameter("dark_core", 1.0 if dark else 0.0)
		mat.set_shader_parameter("fade", 1.0)
		mat.set_shader_parameter("hdr", 2.0)  # step 7b: the 2-frame flash bloomed to a 170 px ball at the showcase camera
		mat.set_shader_parameter("pull", 0.25 * k)
	if _sparks_mat:
		var m: ShaderMaterial = _sparks_mat
		# EDGEFLUX's hit sparks: fast, thin, uneven lengths, bent down by gravity against the drag.
		m.set_shader_parameter("kind", 0)
		m.set_shader_parameter("spread", 1.2)
		m.set_shader_parameter("life_min", 0.18)
		m.set_shader_parameter("life_max", 0.6)
		m.set_shader_parameter("speed_min", 1.0 * k)
		m.set_shader_parameter("speed_max", 5.0 * k)
		m.set_shader_parameter("drag", 2.4)
		m.set_shader_parameter("gravity", 9.5)
		m.set_shader_parameter("delay_spread", 0.015)
		m.set_shader_parameter("size_start", 0.02 * clampf(k, 0.6, 2.0))
		m.set_shader_parameter("size_end", 0.008)
		m.set_shader_parameter("streak", 0.05)
		m.set_shader_parameter("streak_var", 0.75)
		m.set_shader_parameter("taper", 0.7)
		m.set_shader_parameter("hot_time", 0.25)
		m.set_shader_parameter("fade_in", 0.0)
		m.set_shader_parameter("fade_out", 0.45)
		m.set_shader_parameter("cover", 0.1)
		m.set_shader_parameter("hdr", 2.8)
		# Sparks hitting the floor stop on it instead of sinking through.
		m.set_shader_parameter("floor_y", global_position.y - 0.02 if _ground else -1.0e6)
	if _motes_mat:
		var m: ShaderMaterial = _motes_mat
		m.set_shader_parameter("kind", 1)
		m.set_shader_parameter("spread", 1.6)
		m.set_shader_parameter("life_min", 0.45)
		m.set_shader_parameter("life_max", 1.0)
		m.set_shader_parameter("speed_min", 0.3 * k)
		m.set_shader_parameter("speed_max", 1.4 * k)
		m.set_shader_parameter("drag", 2.5)
		m.set_shader_parameter("gravity", -0.45)
		m.set_shader_parameter("turbulence", 0.3)
		m.set_shader_parameter("delay_spread", 0.08)
		m.set_shader_parameter("size_start", 0.03 * clampf(k, 0.6, 2.0))
		m.set_shader_parameter("size_end", 0.01)
		m.set_shader_parameter("fade_in", 0.05)
		m.set_shader_parameter("fade_out", 0.6)
		m.set_shader_parameter("twinkle", 0.6)
		m.set_shader_parameter("cover", 0.08)
		m.set_shader_parameter("hdr", 2.0)
	if _light:
		var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
		var toward: Vector3 = (cam.global_position - global_position).normalized() if cam else _normal
		_light.global_position = global_position + (toward + _normal).normalized() * 0.45 * clampf(k, 0.5, 2.0)
		var e: float = 0.0
		if _t0 >= 0.0:
			# A hard pulse with the flash, then a short tail while the sparks fly; the reach stays
			# short so the floor round the hit is lit, not the whole courtyard.
			# Step 7b: the 5.0 pulse 0.3 m off a wall lit a hard round hot spot on it that the glow
			# swelled into a pale disc (showcase slot 6, the column hit): softer and further out.
			e = k * (2.6 * exp(-since * 9.0) + 1.0 * exp(-since * 3.5)) * smoothstep(0.0, 0.015, since)
		_drive_light(_light, e, 1.7 * clampf(k, 0.5, 2.5))


func _apply_palette() -> void:
	super._apply_palette()
	_push_uniforms()


func _class_defaults() -> Dictionary:
	return {
		&"duration": 0.35,
		&"size": 0.8,
		&"brightness": 0.9,
	}
