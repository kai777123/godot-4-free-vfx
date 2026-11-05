class_name Undalux
extends RefCounted
## Global settings and one-line helpers for UNDALUX.
##
##   Undalux.spawn(self, "projectile_bolt", muzzle_position)
##   Undalux.quality = Undalux.Quality.LOW
##   Undalux.warmup(camera)                      # compile every shader behind a loading screen

enum Quality { LOW, MEDIUM, HIGH }

## Version of the pack.
const VERSION: String = "1.0"
## Oldest Godot the pack runs on: major, minor.
const MIN_GODOT: Array[int] = [4, 4]
const PRESET_DIR_3D: String = "res://addons/undalux_fx/presets/3d/"
const SHADER_DIR: String = "res://addons/undalux_fx/shaders/"
## Frames a warm-up copy stays in the tree: more than one, so every layer is drawn at least once.
const WARMUP_FRAMES: int = 3

## Default quality for every effect whose own quality is set to DEFAULT.
static var quality: Quality = Quality.HIGH
## Wind shared by every effect with use_global_wind on, metres per second. Spray and mist
## drift with it.
static var wind: Vector3 = Vector3.ZERO
static var _version_result: int = -1


## The throwaway node warmup() builds under: frees itself, and everything in it, after
## WARMUP_FRAMES frames.
class WarmupHolder extends Node3D:
	var frames_left: int = Undalux.WARMUP_FRAMES

	func _process(_delta: float) -> void:
		frames_left -= 1
		if frames_left <= 0:
			queue_free()


## True when the engine is new enough for the pack. Every effect calls it as it enters the
## tree; on an older Godot it push_error()s one readable line instead of leaving the scene to
## fail with a parse error somewhere in the addon.
static func check_version() -> bool:
	if _version_result < 0:
		var v: Dictionary = Engine.get_version_info()
		var major: int = v.get("major", 0)
		var minor: int = v.get("minor", 0)
		var ok: bool = major > MIN_GODOT[0] or (major == MIN_GODOT[0] and minor >= MIN_GODOT[1])
		if not ok:
			push_error("UNDALUX needs Godot %d.%d or newer (you have %s)" % [MIN_GODOT[0], MIN_GODOT[1], str(v["string"])])
		_version_result = 1 if ok else 0
	return _version_result == 1


## Element count multiplier for a quality level.
static func quality_factor(q: Quality) -> float:
	match q:
		Quality.LOW:
			return 0.35
		Quality.MEDIUM:
			return 0.65
	return 1.0


## Instances a preset (name like "projectile_bolt", or a full res:// path, or a PackedScene),
## adds it to `parent` at `position` and starts it. A bolt frees itself when it has landed
## and its splash has faded. Returns the new node, or null if the preset is missing.
static func spawn(parent: Node, preset: Variant, position: Variant = null) -> Node:
	var scene: PackedScene = null
	if preset is PackedScene:
		scene = preset
	elif preset is String or preset is StringName:
		var path: String = str(preset)
		if not path.begins_with("res://"):
			path = PRESET_DIR_3D + path + ".tscn"
		if ResourceLoader.exists(path):
			scene = load(path) as PackedScene
	if scene == null or parent == null:
		push_warning("Undalux.spawn: preset not found: %s" % str(preset))
		return null
	var node: Node = scene.instantiate()
	if node is UndaluxEffect3D:
		var e3: UndaluxEffect3D = node
		e3.free_when_done = true
	parent.add_child(node)
	if position is Vector3 and node is Node3D:
		var n3: Node3D = node
		n3.global_position = position
	if node.has_method(&"trigger"):
		node.call(&"trigger")
	return node


## Every preset the pack ships, by bare name.
static func preset_names() -> Array[String]:
	var out: Array[String] = []
	if not DirAccess.dir_exists_absolute(PRESET_DIR_3D):
		return out
	for f: String in DirAccess.get_files_at(PRESET_DIR_3D):
		# An export lists "name.tscn.remap" for a scene it converted to binary.
		var n: String = f.trim_suffix(".remap")
		if n.ends_with(".tscn"):
			out.append(n.get_basename())
	return out


## Builds every preset (or just `presets`, bare names like "projectile_bolt") once under a
## throwaway node, keeps them for WARMUP_FRAMES frames and frees them again, so every shader
## is compiled and every mesh is built before the first real effect appears. With no list it
## also draws one tiny quad per shader file, so a shader no preset shows in its first frames
## is compiled too. On Compatibility (and the Web) a shader program is linked the first time
## it is drawn, so give it a parent that is on screen: a Camera3D is best (the copies go 30 m
## in front of it at 1/1000 scale).
## Nothing in the scene is touched: raycasts are off and no splash is left behind. Call it
## behind a loading screen or a start panel, the way the demos do. Returns the number of
## presets built.
static func warmup(parent: Node, presets: Array[String] = []) -> int:
	if parent == null or not parent.is_inside_tree():
		push_warning("Undalux.warmup: the parent must be inside the tree")
		return 0
	check_version()
	var names: Array[String] = presets if not presets.is_empty() else preset_names()
	var holder: WarmupHolder = WarmupHolder.new()
	holder.name = "UndaluxWarmup"
	holder.scale = Vector3.ONE * 0.001
	if parent is Camera3D:
		# 30 m out, not 0.6 m: still on screen (so every program is linked) but a few pixels
		# at most; at 0.6 m a jet copy showed one burst of spray over the scene (10/20).
		holder.position = Vector3(0.0, 0.0, -30.0)
	parent.add_child(holder)
	if presets.is_empty() and DirAccess.dir_exists_absolute(SHADER_DIR):
		for f: String in DirAccess.get_files_at(SHADER_DIR):
			if not f.ends_with(".gdshader"):
				continue
			var sh: Shader = load(SHADER_DIR + f) as Shader
			if sh == null:
				continue
			var m: ShaderMaterial = ShaderMaterial.new()
			m.shader = sh
			var mi: MeshInstance3D = MeshInstance3D.new()
			mi.mesh = _warm_quad(0.5)
			mi.material_override = m
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			holder.add_child(mi)
			park_warm_material(m, mi.global_position)
	var n: int = 0
	for preset_name: String in names:
		var scene: PackedScene = _preset_scene(preset_name)
		if scene == null:
			push_warning("Undalux.warmup: preset not found: %s" % preset_name)
			continue
		var node: Node = scene.instantiate()
		if node is UndaluxEffect3D:
			_warm_3d(node as UndaluxEffect3D, holder)
		else:
			node.free()
			continue
		n += 1
	return n


## A bare warm-up quad draws its shader with the default uniforms, and the emitter frame
## (em_origin / em_x / em_y / em_z, a bolt's shot ends, a puddle's centre) defaults to the
## world origin at full size: a water bolt and a pour column then stood in the middle of the
## scene for the warm-up frames (found 10/20 in the demo). This puts that frame on the quad
## itself at 1/1000 scale. Only uniforms the shader declares are set.
## The same for a warm-up copy of a preset: its world-space settings (a jet's target_point,
## a floor or water height) are moved to where the copy is, so the copy draws at its own
## 1/1000 size there and not at the world origin at full size. Call after it is in the tree.
static func park_warm_node(node: Node, at: Vector3) -> void:
	if node.get(&"target_point") != null:
		node.set(&"target_point", at + Vector3(0.002, 0.0, 0.0))
	for p: StringName in [&"floor_y", &"surface_y"]:
		if node.get(p) != null:
			node.set(p, at.y - 0.002)


static func park_warm_material(m: ShaderMaterial, at: Vector3) -> void:
	if m == null or m.shader == null:
		return
	var declared: Dictionary = {}
	for u: Dictionary in m.shader.get_shader_uniform_list():
		declared[u["name"]] = true
	var t: float = 0.001
	var at4: Vector4 = Vector4(at.x, at.y, at.z, 0.0)
	var values: Dictionary = {
		"em_origin": at, "em_x": Vector3(t, 0.0, 0.0), "em_y": Vector3(0.0, t, 0.0),
		"em_z": Vector3(0.0, 0.0, t), "puddle_center": at, "ud_shot_start": at4, "ud_shot_end": at4,
	}
	for k: String in values:
		if declared.has(k):
			m.set_shader_parameter(k, values[k])


static func _preset_scene(preset_name: String) -> PackedScene:
	var path: String = preset_name
	if not path.begins_with("res://"):
		path = PRESET_DIR_3D + preset_name + ".tscn"
	if not ResourceLoader.exists(path):
		return null
	return load(path) as PackedScene


static func _warm_quad(size: float) -> QuadMesh:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(size, size)
	return quad


static func _warm_3d(fx: UndaluxEffect3D, holder: Node3D) -> void:
	fx.light_enabled = false
	_quiet(fx)
	if fx.has_method(&"get_target"):
		var mi: MeshInstance3D = MeshInstance3D.new()
		var box: BoxMesh = BoxMesh.new()
		box.size = Vector3.ONE * 0.5
		mi.mesh = box
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(mi)
		mi.add_child(fx)
	else:
		holder.add_child(fx)
	park_warm_node(fx, fx.global_position)
	_start(fx)


## A warm-up copy must not touch the scene: no raycasts, nothing left behind on a hit.
static func _quiet(node: Node) -> void:
	var flags: Array[StringName] = [&"use_raycast", &"ground_from_raycast", &"from_raycast"]
	for p: StringName in flags:
		if node.get(p) != null:
			node.set(p, false)
	if node.get(&"impact_preset") != null:
		node.set(&"impact_preset", "")
	if node.get(&"impact_scene") != null:
		node.set(&"impact_scene", null)


## Starts a warm-up copy the way a game would, so every layer it has is built and drawn.
static func _start(fx: Node) -> void:
	if fx.has_method(&"fire"):
		fx.call(&"fire", Vector3.FORWARD)
	elif fx.has_method(&"is_one_shot") and fx.call(&"is_one_shot"):
		fx.call(&"trigger")
