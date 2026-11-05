@tool
class_name VulnaluxEffect3D
extends Node3D
## Base of every VULNALUX 3D node: the palette, quality, seed, a clock, one material per layer
## per instance, and the flash light. A node builds its layers itself; this keeps the shared
## plumbing in one place. The free pack is bloodless: every node draws sparks and dust.
##
## The clock: `_t` counts this node's own seconds and is pushed to every material as `vx_time`
## each frame, so the effects follow pause, time scale and --fixed-fps captures exactly.

## Colours. Empty = Vulnalux.default_palette("spark"). A palette marked as blood is drawn as
## spark (the free pack has no blood).
@export var palette: VulnaluxPalette:
	set(value):
		palette = value
		_palette_dirty = true
## The full pack's per-node blood switch. The free pack draws the bloodless look whatever it says;
## it is kept so a scene upgraded to the full pack keeps its setting.
@export var blood_mode: Vulnalux.BloodMode = Vulnalux.BloodMode.DEFAULT:
	set(value):
		blood_mode = value
		_palette_dirty = true
@export_enum("DEFAULT", "LOW", "MEDIUM", "HIGH") var quality: int = 0
## 0 = a different seed per instance.
@export var seed: int = 0
@export_group("Light")
## The short flash light at a hit (OmniLight3D, no shadow, no specular).
@export var light_enabled: bool = true
@export_range(0.0, 8.0, 0.01, "or_greater") var light_strength: float = 1.0

var _materials: Array[ShaderMaterial] = []
var _lights: Array[OmniLight3D] = []
var _t: float = 0.0
var _effective_seed: int = 1
var _palette_dirty: bool = true
var _blood_seen: bool = true


func _enter_tree() -> void:
	Vulnalux.check_version()


func _ready() -> void:
	_effective_seed = seed if seed != 0 else int(get_instance_id() % 9973) + 1


func _process(delta: float) -> void:
	_t += delta
	# Vulnalux.blood is global: a change there reaches every node on its next frame.
	var b_now: bool = is_blood()
	if b_now != _blood_seen:
		_blood_seen = b_now
		_palette_dirty = true
	if _palette_dirty:
		_palette_dirty = false
		_apply_palette()
	for m: ShaderMaterial in _materials:
		if m != null:
			m.set_shader_parameter("vx_time", _t)
	_tick(delta)


## Per-frame work of the node, after vx_time is pushed.
func _tick(_delta: float) -> void:
	pass


## The node's clock in seconds (what `vx_time` is in its shaders).
func now() -> float:
	return _t


## Whether this node draws blood right now: never in the free pack.
func is_blood() -> bool:
	return false


## The palette in use: the node's own when it is a bloodless one, otherwise spark.
func get_palette() -> VulnaluxPalette:
	return Vulnalux.bloodless_of(palette)


func quality_factor() -> float:
	var q: int = quality - 1 if quality > 0 else int(Vulnalux.quality)
	return Vulnalux.quality_factor(q as Vulnalux.Quality)


## Average scale of the global basis: world-size uniforms are divided by it.
func world_scale() -> float:
	var b: Basis = global_basis if is_inside_tree() else basis
	var s: Vector3 = b.get_scale()
	return (absf(s.x) + absf(s.y) + absf(s.z)) / 3.0


## A new ShaderMaterial for this instance (never shared: each carries its own seed and time).
func _make_material(shader_path: String) -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = load(shader_path) as Shader
	_materials.append(mat)
	get_palette().apply_to(mat, Vulnalux.renderer_gain())
	mat.set_shader_parameter("vx_time", _t)
	mat.set_shader_parameter("blood", is_blood())
	return mat


func _forget_material(mat: ShaderMaterial) -> void:
	_materials.erase(mat)


func _apply_palette() -> void:
	var pal: VulnaluxPalette = get_palette()
	var gain: float = Vulnalux.renderer_gain()
	var b: bool = is_blood()
	for mat: ShaderMaterial in _materials:
		if mat == null:
			continue
		pal.apply_to(mat, gain)
		mat.set_shader_parameter("blood", b)
	for l: OmniLight3D in _lights:
		if is_instance_valid(l):
			l.light_color = pal.light


## An OmniLight3D child in the palette's light colour, off until _drive_light().
func _make_light() -> OmniLight3D:
	if not light_enabled:
		return null
	var l: OmniLight3D = OmniLight3D.new()
	l.name = "VulnaluxLight%d" % _lights.size()
	l.shadow_enabled = false
	l.light_energy = 0.0
	l.light_specular = 0.25
	l.visible = false
	l.light_color = get_palette().light
	add_child(l, false, Node.INTERNAL_MODE_BACK)
	_lights.append(l)
	return l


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


## For a web warm-up (a demo's first load): start once inside a tiny copy so every shader the
## node draws gets compiled. The default plays trigger().
func warm_poke() -> void:
	trigger()


## Plays the effect once with its own settings (a benchmark's or a "play" button's call).
func trigger() -> void:
	pass


## Back to the state right after _ready: every mark, drop and light gone.
func reset() -> void:
	pass


## The pseudo-random 0..1 for (`i`, `salt`) under this node's seed.
func rand01(i: int, salt: float = 0.0) -> float:
	var s: float = sin(float(i) * 12.9898 + float(_effective_seed) * 78.233 + salt * 37.719) * 43758.5453
	return s - floorf(s)
