@tool
@icon("res://addons/glyphlux_fx/icons/effect.svg")
class_name GlyphluxEffect3D
extends Node3D
## Base class for every GLYPHLUX 3D node. Handles the school/palette/seed/quality exports,
## per-instance material duplication and reset(). The bolt and the impact override `_build()`
## with their own layers. The free pack draws the dark school only: `school` stays DARK.

const _PARTICLE_SHADER: String = "res://addons/glyphlux_fx/shaders/glyphlux_particles.gdshader"

## Which of the three schools this effect belongs to. The free pack has the dark school only:
## any other value is read as DARK (holy and arcane are in the full pack).
@export var school: Glyphlux.School = Glyphlux.School.HOLY:
	set(value):
		if value != Glyphlux.School.DARK:
			value = Glyphlux.School.DARK
		var changed: bool = value != school
		school = value
		if changed and palette == null:
			_palette_dirty = true
			_rebuild_queued = true
## Colours. Null falls back to Glyphlux.default_palette(school).
@export var palette: GlyphluxPalette:
	set(value):
		palette = value
		_palette_dirty = true
## DEFAULT follows Glyphlux.quality.
@export_enum("DEFAULT", "LOW", "MEDIUM", "HIGH") var quality: int = 0:
	set(value):
		quality = value
		_rebuild_queued = true
## Per-instance random seed. 0 picks one from this node's instance id.
@warning_ignore("shadowed_global_identifier")
@export var seed: int = 0
## Start automatically when the node enters the tree at runtime.
@export var autostart: bool = true

@export_group("Light")
## Adds an OmniLight3D in the palette's light colour that follows the effect, so it lights the
## body and the floor round it (shadows off).
@export var light_enabled: bool = true
## Multiplies the light's brightness. 0 keeps the light off.
@export_range(0.0, 8.0, 0.01, "or_greater") var light_strength: float = 1.0

var _layers: Array[GeometryInstance3D] = []
var _materials: Array[ShaderMaterial] = []
var _host_mesh: MeshInstance3D
var _host_prev_material: Material
var _host_prev_override: Material
var _effective_seed: int = 1
var _palette_dirty: bool = true
var _rebuild_queued: bool = false
var _built: bool = false
var _fallback_palette: GlyphluxPalette
var _lights: Array[OmniLight3D] = []


func _init() -> void:
	school = Glyphlux.School.DARK


func _enter_tree() -> void:
	Glyphlux.check_version()


func _ready() -> void:
	_effective_seed = seed if seed != 0 else int(get_instance_id() % 1000000007)
	if Engine.is_editor_hint() or autostart:
		_build()
		# Exports set before the node entered the tree (school, method, style...) asked for a
		# rebuild that this build already covers. Left queued, the next frame tore the layers
		# down and built them again under clashing names (step 3, mark_test's ARCANE sigil).
		_rebuild_queued = false


func _process(_delta: float) -> void:
	if _rebuild_queued:
		reset()
		_build()
		_rebuild_queued = false
	if _palette_dirty and _built:
		_apply_palette()
		_palette_dirty = false


## The palette this effect actually draws with: its own, or the school's default.
func get_palette() -> GlyphluxPalette:
	if palette:
		return palette
	var def: GlyphluxPalette = Glyphlux.default_palette(school)
	if def:
		return def
	if _fallback_palette == null:
		_fallback_palette = GlyphluxPalette.new()
	return _fallback_palette


func quality_factor() -> float:
	if quality == 0:
		return Glyphlux.quality_factor(Glyphlux.quality)
	return Glyphlux.quality_factor((quality - 1) as Glyphlux.Quality)


## The average scale of this node's global basis: how much a world-space uniform (a line
## width, a radius) needs correcting so the effect reads the same size regardless of how the
## parent scaled it (PASS.md M12).
func world_scale() -> float:
	var b: Basis = global_basis if is_inside_tree() else basis
	return (b.get_scale().x + b.get_scale().y + b.get_scale().z) / 3.0


## Loads `shader_path` and returns a new ShaderMaterial for this instance - never shared
## with another GlyphluxEffect3D, even one with the same shader and palette, because each
## carries its own seed and its own glow_gain.
func _make_material(shader_path: String) -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	var sh: Shader = load(shader_path) as Shader
	mat.shader = sh
	_materials.append(mat)
	return mat


## palette.emission * Glyphlux.renderer_gain(), pushed to every material's glow_gain in one
## place (NOTES.md decision 3).
func _apply_palette() -> void:
	var pal: GlyphluxPalette = get_palette()
	var gain: float = Glyphlux.renderer_gain()
	for mat: ShaderMaterial in _materials:
		if mat == null:
			continue
		pal.apply_to(mat)
		mat.set_shader_parameter("glow_gain", gain)
	for l: OmniLight3D in _lights:
		if is_instance_valid(l):
			l.light_color = pal.light_col


## An OmniLight3D child in the palette's light colour, off until _drive_light() turns it up.
## Null when light_enabled is off.
func _make_light() -> OmniLight3D:
	if not light_enabled:
		return null
	var l: OmniLight3D = OmniLight3D.new()
	l.name = "GlyphluxLight%d" % _lights.size()
	l.shadow_enabled = false
	l.light_energy = 0.0
	# k45 (10/22, "white light off the centre lights the statue too much"): no specular. The
	# light is the school's colour; its white highlight sat on the knight's shoulders as spots.
	l.light_specular = 0.0
	l.visible = false
	l.light_color = get_palette().light_col
	add_child(l, false, Node.INTERNAL_MODE_BACK)
	_lights.append(l)
	return l


## Sets a light made by _make_light(): `energy` at full strength (times light_strength) and its
## reach in metres before the node's scale.
func _drive_light(l: OmniLight3D, energy: float, range_m: float) -> void:
	if l == null or not is_instance_valid(l):
		return
	var e: float = energy * light_strength
	var on: bool = light_enabled and e > 0.003
	if l.visible != on:
		l.visible = on
	if on:
		l.light_energy = e
		l.omni_range = maxf(range_m * world_scale(), 0.05)


## A layer of shared GPU particles (shaders/glyphlux_particles): `mesh` is GlyphluxMeshes.puffs()
## or surface_points(). `top_level` layers sit at the world origin (a bolt's path is in world
## space); the others follow this node. Returns the material to set the particle uniforms on.
func _add_particles(layer_name: String, mesh: Mesh, priority: int, top_level: bool = false, aabb_half: float = 4.0) -> ShaderMaterial:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = layer_name
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.top_level = top_level
	mi.custom_aabb = AABB(Vector3.ONE * -aabb_half, Vector3.ONE * aabb_half * 2.0)
	var mat: ShaderMaterial = _make_material(_PARTICLE_SHADER)
	mat.render_priority = priority
	mat.set_shader_parameter("seed", float(_effective_seed % 997) * 0.37 + float(_materials.size()) * 1.7)
	mi.material_override = mat
	add_child(mi)
	if top_level:
		mi.global_transform = Transform3D.IDENTITY
	_layers.append(mi)
	return mat


## Plays the effect once with its own settings: what a benchmark or a "play" button calls
## without knowing the node's kind (each node overrides it with its own start call).
func trigger() -> void:
	pass


## Builds the layers (child nodes + materials). Every node overrides this; the base draws
## nothing.
func _build() -> void:
	_teardown()
	_built = true
	_palette_dirty = true
	_apply_palette()


## Reverses _build(): frees every child/material it made and restores the host mesh's
## material state exactly as it was. Safe to call even when nothing was built.
func reset() -> void:
	_teardown()
	_built = false


func _teardown() -> void:
	for l in _layers:
		if is_instance_valid(l):
			l.queue_free()
	_layers.clear()
	for lt: OmniLight3D in _lights:
		if is_instance_valid(lt):
			lt.queue_free()
	_lights.clear()
	_materials.clear()
	if _host_mesh and is_instance_valid(_host_mesh):
		_host_mesh.material_override = _host_prev_override
		if _host_mesh.mesh and _host_mesh.mesh.get_surface_count() > 0:
			_host_mesh.set_surface_override_material(0, _host_prev_material)
	_host_mesh = null


## Read by core_test / the strict checks: how many materials/children this instance built
## and which shaders it used.
func _dev_report() -> Dictionary:
	var shader_paths: Array[String] = []
	for mat in _materials:
		if mat and mat.shader:
			shader_paths.append(mat.shader.resource_path)
	return {
		"materials": _materials.size(),
		"children": _layers.size(),
		"shaders": shader_paths,
		"seed": _effective_seed,
		"built": _built,
	}


## Per-class defaults for inherited exports. Subclasses extend this instead of assigning
## values in _init(), so @tool instances keep their "Revert" button.
func _class_defaults() -> Dictionary:
	return {}


func _property_can_revert(property: StringName) -> bool:
	return _class_defaults().has(property)


func _property_get_revert(property: StringName) -> Variant:
	return _class_defaults().get(property)
