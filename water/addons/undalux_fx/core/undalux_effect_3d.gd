@tool
@icon("res://addons/undalux_fx/icons/effect.svg")
class_name UndaluxEffect3D
extends Node3D
## Base class for UNDALUX 3D effects. Handles timing, fading, one-shot triggering, the
## palette, wind and an optional light. Geometry lives in internal child nodes, so it is
## never saved into scenes and never shows up in the scene tree.

## Emitted when a one-shot has finished, or when stop() has fully faded a looping effect.
signal finished

enum QualitySetting { DEFAULT, LOW, MEDIUM, HIGH }

## Strength of the effect, 0 = off, 1 = full.
@export_range(0.0, 1.0, 0.01) var amount: float = _default(&"amount", 1.0)
## Playback speed.
@export_range(0.0, 4.0, 0.01) var time_scale: float = _default(&"time_scale", 1.0)
## Start when the node enters the tree at runtime. When off, call play() or trigger().
@export var autoplay: bool = _default(&"autoplay", true)
## Seconds play() and stop() take to fade in and out (looping effects).
@export_range(0.0, 30.0, 0.01, "or_greater") var fade_time: float = _default(&"fade_time", 0.6)
## Animate inside the editor viewport. One-shots repeat every preview_interval seconds.
@export var preview_in_editor: bool = true
## Seconds between repeats of a one-shot in the editor preview.
@export_range(0.5, 20.0, 0.1) var preview_interval: float = _default(&"preview_interval", 3.5)
## Random seed. 0 picks a different seed for every instance.
@export var random_seed: int = 0
## Colours. Leave empty for the default fresh-water palette.
@export var palette: UndaluxPalette = _default(&"palette", null):
	set(value):
		palette = value
		_palette_dirty = true
## Element counts. DEFAULT follows Undalux.quality.
@export var quality: QualitySetting = QualitySetting.DEFAULT:
	set(value):
		quality = value
		_rebuild_queued = true

@export_group("Wind")
## Add Undalux.wind. Spray and mist drift with it.
@export var use_global_wind: bool = true
## Extra wind for this node, metres per second.
@export var wind: Vector3 = _default(&"wind", Vector3.ZERO)

@export_group("Light")
## Adds an OmniLight3D that follows the effect. Off by default: most water nodes read from
## the scene's own light, not a glow of their own.
@export var light_enabled: bool = _default(&"light_enabled", false):
	set(value):
		light_enabled = value
		_rebuild_queued = true
## Light brightness at full strength.
@export_range(0.0, 64.0, 0.01, "or_greater") var light_energy: float = _default(&"light_energy", 1.0)
## Light reach in metres before node scale.
@export_range(0.0, 100.0, 0.01, "or_greater") var light_range: float = _default(&"light_range", 4.0)
## Cast shadows from the light (costly; off by default).
@export var light_shadows: bool = false

## Set by Undalux.spawn(): free the node when a one-shot finishes.
var free_when_done: bool = false
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var seed_value: int = 1
var _time: float = 0.0
var _level: float = 0.0
var _running: bool = false
var _finished_emitted: bool = true
var _burst_age: float = -1.0
var _preview_clock: float = 0.0
var _layers: Array[GeometryInstance3D] = []
var _layer_materials: Array[ShaderMaterial] = []
var _light: OmniLight3D
var _pixel_angle: float = 0.002
var _last_pos: Vector3 = Vector3.ZERO
var _velocity: Vector3 = Vector3.ZERO
var _rebuild_queued: bool = false
var _palette_dirty: bool = true
var _built: bool = false
var _fallback_palette: UndaluxPalette


func _enter_tree() -> void:
	Undalux.check_version()


func _ready() -> void:
	if random_seed != 0:
		rng.seed = random_seed
	else:
		rng.randomize()
	seed_value = rng.randi_range(1, 1 << 30)
	_last_pos = global_position
	_rebuild()
	if Engine.is_editor_hint():
		if preview_in_editor:
			_start_preview()
	elif autoplay:
		if is_one_shot():
			trigger()
		else:
			_running = true
			_level = 1.0
			_finished_emitted = false
	_process(0.0)


func _process(delta: float) -> void:
	if _rebuild_queued:
		_rebuild()
	if Engine.is_editor_hint():
		_palette_dirty = true
	if Engine.is_editor_hint() and not preview_in_editor:
		_set_visible(false)
		if _light:
			_light.visible = false
		return
	var dt: float = delta * time_scale
	_time = fmod(_time + dt, 3600.0)
	if delta > 0.0:
		var pos: Vector3 = global_position
		_velocity = _velocity.lerp((pos - _last_pos) / delta, clampf(delta * 8.0, 0.0, 1.0))
		_last_pos = pos
	if is_one_shot():
		_process_one_shot(delta, dt)
	else:
		var target: float = 1.0 if _running else 0.0
		_level = move_toward(_level, target, delta / maxf(fade_time, 0.001)) if fade_time > 0.0 else target
		if not _running and _level <= 0.0 and not _finished_emitted:
			_finished_emitted = true
			finished.emit()
			if free_when_done and not Engine.is_editor_hint():
				queue_free()
	_set_visible(_is_active())
	_update_pixel_angle()
	_tick(dt)
	_push_common()


func _process_one_shot(delta: float, dt: float) -> void:
	if _burst_age >= 0.0:
		_burst_age += dt
		_level = 1.0
		if _burst_age > get_duration():
			_burst_age = -1.0
			_level = 0.0
			if not _finished_emitted:
				_finished_emitted = true
				finished.emit()
				if free_when_done and not Engine.is_editor_hint():
					queue_free()
	if Engine.is_editor_hint() and preview_in_editor:
		_preview_clock += delta
		if _preview_clock >= maxf(preview_interval, get_duration() * 0.5):
			_preview_clock = 0.0
			trigger()


## Starts a looping effect (fades in over fade_time).
func play() -> void:
	if is_one_shot():
		trigger()
		return
	_running = true
	_finished_emitted = false


## Stops a looping effect (fades out over fade_time, then emits finished).
func stop() -> void:
	_running = false


func is_playing() -> bool:
	return _burst_age >= 0.0 if is_one_shot() else _running


## Restarts a one-shot effect from the beginning. On a looping effect (a stream, a vortex,
## rain) it is the same as play(), so Undalux.spawn() starts either kind with one call.
func trigger() -> void:
	_burst_age = 0.0
	_level = 1.0
	_finished_emitted = false
	_preview_clock = 0.0
	if not is_one_shot():
		_running = true
	_on_trigger()


## Changes amount smoothly over `seconds`.
func set_amount_smooth(value: float, seconds: float) -> void:
	var tw: Tween = create_tween()
	tw.tween_property(self, "amount", clampf(value, 0.0, 1.0), maxf(seconds, 0.0))


## amount multiplied by the play/stop fade.
func effective_amount() -> float:
	return clampf(amount, 0.0, 1.0) * _level


func world_scale() -> float:
	var b: Basis = global_basis if is_inside_tree() else basis
	return (b.get_scale().x + b.get_scale().y + b.get_scale().z) / 3.0


## Wind acting on this effect, in world units per second.
func get_wind() -> Vector3:
	var w: Vector3 = wind
	if use_global_wind:
		w += Undalux.wind
	return w * world_scale()


## Seconds since the last trigger(), or -1 when a one-shot is idle.
func get_age() -> float:
	return _burst_age


## Effect time in seconds. The same clock soak points and ripples are stamped with.
func get_time() -> float:
	return _time


func get_palette() -> UndaluxPalette:
	if palette:
		return palette
	if _fallback_palette == null:
		_fallback_palette = UndaluxPalette.new()
	return _fallback_palette


func quality_factor() -> float:
	match quality:
		QualitySetting.LOW:
			return Undalux.quality_factor(Undalux.Quality.LOW)
		QualitySetting.MEDIUM:
			return Undalux.quality_factor(Undalux.Quality.MEDIUM)
		QualitySetting.HIGH:
			return Undalux.quality_factor(Undalux.Quality.HIGH)
	return Undalux.quality_factor(Undalux.quality)


## Element count for a layer, scaled by quality.
func count_for(base: int) -> int:
	return maxi(1, roundi(float(base) * quality_factor()))


## Rebuilds every layer (call after changing counts or shapes from code).
func rebuild() -> void:
	_rebuild_queued = true


func is_built() -> bool:
	return _built


func get_camera() -> Camera3D:
	if not is_inside_tree():
		return null
	if Engine.is_editor_hint():
		if Engine.has_singleton(&"EditorInterface"):
			var ei: Object = Engine.get_singleton(&"EditorInterface")
			var obj: Object = ei.call(&"get_editor_viewport_3d", 0)
			var vp: SubViewport = obj as SubViewport
			if vp:
				return vp.get_camera_3d()
		return null
	return get_viewport().get_camera_3d()


# ---------------------------------------------------------------- virtuals

## True for effects that play once (splashes, pours, bursts of rain).
func is_one_shot() -> bool:
	return false


## Length of a one-shot in seconds (scaled time).
func get_duration() -> float:
	return 2.0


## Half size of the area the effect can draw in, before node scale (for culling).
func _extent() -> Vector3:
	return Vector3(3.0, 3.0, 3.0)


## Per-class defaults for inherited exports. Subclasses extend this dictionary instead of
## assigning values in _init(). Properties initialised through _default() have no constant
## default, so Godot always stores them in the scene and a saved value never reverts.
func _class_defaults() -> Dictionary:
	return {}


func _default(property: StringName, fallback: Variant) -> Variant:
	return _class_defaults().get(property, fallback)


func _property_can_revert(property: StringName) -> bool:
	return _class_defaults().has(property)


func _property_get_revert(property: StringName) -> Variant:
	return _class_defaults().get(property)


## Create layers.
func _build() -> void:
	pass


## Advance by a scaled delta and update shader parameters.
func _tick(_delta: float) -> void:
	pass


func _on_trigger() -> void:
	pass


# ---------------------------------------------------------------- layers

## Creates an internal, top-level layer driven by `shader`.
func make_layer(shader: Shader, mesh: Mesh, priority: int = 0) -> ShaderMaterial:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.top_level = true
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = shader
	mat.render_priority = priority
	mat.set_shader_parameter("seed", seed_value + _layers.size() * 7919)
	mi.material_override = mat
	add_child(mi, false, Node.INTERNAL_MODE_BACK)
	mi.global_transform = Transform3D.IDENTITY
	_layers.append(mi)
	_layer_materials.append(mat)
	return mat


## The MeshInstance3D a layer draws into, so an effect can give it a skeleton and skin
## (the wet shell on an animated character) or its own transform.
func get_layer_node(mat: ShaderMaterial) -> MeshInstance3D:
	var i: int = _layer_materials.find(mat)
	return _layers[i] as MeshInstance3D if i >= 0 else null


func set_layer_enabled(mat: ShaderMaterial, on: bool) -> void:
	var i: int = _layer_materials.find(mat)
	if i >= 0:
		_layers[i].set_meta(&"undalux_off", not on)
		if not on:
			_layers[i].visible = false


## True while a layer is drawn, false once set_layer_enabled() has switched it off (and for
## a material that is not one of this effect's layers at all). The meta the flag lives in is
## a Variant, so the branch here is what turns it into a real bool - handing the comparison
## straight to a typed parameter is an error under the strict warning set.
func is_layer_enabled(mat: ShaderMaterial) -> bool:
	var i: int = _layer_materials.find(mat)
	if i < 0:
		return false
	if _layers[i].get_meta(&"undalux_off", false) == true:
		return false
	return true


## Lets a layer keep the transform the effect gives it instead of being pinned to the world
## origin. The wet shell needs this: it follows the target mesh and, on an animated
## character, carries the target's skin and skeleton.
func set_layer_own_transform(mat: ShaderMaterial, on: bool) -> void:
	var mi: MeshInstance3D = get_layer_node(mat)
	if mi:
		mi.set_meta(&"undalux_own_xform", on)


## Gives one layer an emitter transform of its own instead of _emitter_transform(). A pour's
## splash and mist sit at the bottom of the fall, not at the node's own position.
func set_layer_emitter(mat: ShaderMaterial, xform: Transform3D, on: bool = true) -> void:
	var mi: MeshInstance3D = get_layer_node(mat)
	if mi:
		mi.set_meta(&"undalux_emitter", xform)
		mi.set_meta(&"undalux_emitter_on", on)


func set_layer_mesh(mat: ShaderMaterial, mesh: Mesh) -> void:
	var mi: MeshInstance3D = get_layer_node(mat)
	if mi:
		mi.mesh = mesh


## Sets one shader parameter on every layer.
func set_all(param: StringName, value: Variant) -> void:
	for m in _layer_materials:
		m.set_shader_parameter(param, value)


func _rebuild() -> void:
	_rebuild_queued = false
	for mi in _layers:
		remove_child(mi)
		mi.queue_free()
	_layers.clear()
	_layer_materials.clear()
	# The light is kept across rebuilds on purpose. Freeing a light in the same frame as the
	# geometry it lit makes the renderer print "BUG, indexing did not unpair geometries from
	# light" (an engine-internal check), and a rebuild happens whenever a count changes or a
	# skinned target is reset.
	if _light != null and not light_enabled:
		remove_child(_light)
		_light.queue_free()
		_light = null
	if light_enabled and _light == null:
		_light = OmniLight3D.new()
		add_child(_light, false, Node.INTERNAL_MODE_BACK)
	if _light != null:
		_light.light_color = get_palette().light
		_light.shadow_enabled = light_shadows
	_build()
	_palette_dirty = true
	_built = true


func _start_preview() -> void:
	if is_one_shot():
		trigger()
	else:
		_running = true
		_level = 1.0
		_finished_emitted = false


func _is_active() -> bool:
	if is_one_shot():
		return _burst_age >= 0.0 and amount > 0.0
	return effective_amount() > 0.0005


func _set_visible(on: bool) -> void:
	for mi in _layers:
		mi.visible = on and mi.get_meta(&"undalux_off", false) != true


func _update_pixel_angle() -> void:
	var cam: Camera3D = get_camera()
	if cam and cam.projection == Camera3D.PROJECTION_PERSPECTIVE:
		var h: float = float(get_viewport().get_visible_rect().size.y) if not Engine.is_editor_hint() else 720.0
		_pixel_angle = 2.0 * tan(deg_to_rad(cam.fov) * 0.5) / maxf(h, 1.0)


## Light intensity 0..1 for this frame; the light is hidden at 0.
func set_light_level(level: float, color: Color = Color(0, 0, 0, 0)) -> void:
	if _light == null:
		return
	var s: float = world_scale()
	_light.light_energy = light_energy * maxf(level, 0.0)
	_light.omni_range = light_range * s
	_light.visible = level > 0.001 and visible
	_light.shadow_enabled = light_shadows
	if color.a > 0.0:
		_light.light_color = color


## World y of the floor below `from`, from one raycast of `reach` metres straight down.
## Gives `fallback` back when there is no physics world (the editor preview) or nothing was
## hit. Puddles, drips and footstep splashes use this to find the ground once.
func ground_below(from: Vector3, reach: float, fallback: float) -> float:
	if not is_inside_tree() or Engine.is_editor_hint():
		return fallback
	var world3: World3D = get_world_3d()
	var space: PhysicsDirectSpaceState3D = world3.direct_space_state if world3 else null
	if space == null:
		return fallback
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		from, from - Vector3(0.0, maxf(reach, 0.01), 0.0))
	var hit: Dictionary = space.intersect_ray(q)
	if hit.is_empty():
		return fallback
	var pos: Vector3 = hit.get("position", from)
	return pos.y


func get_light() -> OmniLight3D:
	return _light


## Transform the elements are placed from. Defaults to the node itself.
func _emitter_transform() -> Transform3D:
	return global_transform


func _push_common() -> void:
	var t: Transform3D = _emitter_transform()
	var s: float = world_scale()
	var ext: Vector3 = _extent() * s
	var aabb: AABB = AABB(t.origin - ext - Vector3.ONE * 2.0, ext * 2.0 + Vector3.ONE * 4.0)
	var pal: UndaluxPalette = get_palette()
	var w: Vector3 = get_wind()
	for i in _layers.size():
		var gi: GeometryInstance3D = _layers[i]
		gi.custom_aabb = aabb
		if gi.top_level and gi.get_meta(&"undalux_own_xform", false) != true and gi.global_transform != Transform3D.IDENTITY:
			gi.global_transform = Transform3D.IDENTITY
		var m: ShaderMaterial = _layer_materials[i]
		var lt: Transform3D = t
		if gi.get_meta(&"undalux_emitter_on", false) == true:
			lt = gi.get_meta(&"undalux_emitter", t)
		m.set_shader_parameter("time", _time)
		m.set_shader_parameter("ux_time", _time)
		m.set_shader_parameter("level", effective_amount())
		m.set_shader_parameter("age", _burst_age)
		m.set_shader_parameter("em_origin", lt.origin)
		m.set_shader_parameter("em_x", lt.basis.x)
		m.set_shader_parameter("em_y", lt.basis.y)
		m.set_shader_parameter("em_z", lt.basis.z)
		m.set_shader_parameter("em_velocity", _velocity)
		m.set_shader_parameter("wind", w)
		m.set_shader_parameter("pixel_angle", _pixel_angle)
		if _palette_dirty:
			pal.apply_to(m)
	if _palette_dirty and _light:
		_light.light_color = pal.light
	_palette_dirty = false
