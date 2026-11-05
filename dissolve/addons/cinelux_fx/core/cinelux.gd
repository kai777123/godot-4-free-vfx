class_name Cinelux
extends RefCounted
## Global settings and helper functions for CINELUX.
## Lite version: CineluxDeathBolt3D and its three presets. The full pack adds the dissolve,
## shatter, soul, remains, slash, doom and miasma nodes, Cinelux.apply() and 2D.

enum Quality { LOW, MEDIUM, HIGH }

const VERSION: String = "1.0.0"
const MIN_GODOT: Array[int] = [4, 4]
const PRESET_DIR_3D: String = "res://addons/cinelux_fx/presets/3d/"
const SHADER_DIR: String = "res://addons/cinelux_fx/shaders/"
const WARMUP_FRAMES: int = 3

static var quality: Quality = Quality.HIGH
static var wind: Vector3 = Vector3.ZERO
static var _version_result: int = -1


class WarmupHolder extends Node3D:
	var frames_left: int = Cinelux.WARMUP_FRAMES

	func _process(_delta: float) -> void:
		frames_left -= 1
		if frames_left <= 0:
			queue_free()


static func check_version() -> bool:
	if _version_result < 0:
		var v: Dictionary = Engine.get_version_info()
		var major: int = v.get("major", 0)
		var minor: int = v.get("minor", 0)
		var ok: bool = major > MIN_GODOT[0] or (major == MIN_GODOT[0] and minor >= MIN_GODOT[1])
		if not ok:
			push_error("CINELUX needs Godot %d.%d or newer (you have %s)" % [MIN_GODOT[0], MIN_GODOT[1], str(v["string"])])
		_version_result = 1 if ok else 0
	return _version_result == 1


static func quality_factor(q: Quality) -> float:
	match q:
		Quality.LOW:
			return 0.35
		Quality.MEDIUM:
			return 0.65
	return 1.0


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
		push_warning("Cinelux.spawn: preset not found: %s" % str(preset))
		return null
	var node: Node = scene.instantiate()
	if node is CineluxEffect3D:
		var e3: CineluxEffect3D = node
		e3.free_when_done = true
	parent.add_child(node)
	if position is Vector3 and node is Node3D:
		var n3: Node3D = node
		n3.global_position = position
	if node.has_method(&"trigger"):
		node.call(&"trigger")
	return node


static func preset_names() -> Array[String]:
	var out: Array[String] = []
	if not DirAccess.dir_exists_absolute(PRESET_DIR_3D):
		return out
	for f: String in DirAccess.get_files_at(PRESET_DIR_3D):
		var n: String = f.trim_suffix(".remap")
		if n.ends_with(".tscn"):
			out.append(n.get_basename())
	return out


static func warmup(parent: Node, presets: Array[String] = []) -> int:
	if parent == null or not parent.is_inside_tree():
		push_warning("Cinelux.warmup: parent must be inside the tree")
		return 0
	check_version()
	var names: Array[String] = presets if not presets.is_empty() else preset_names()
	var holder: WarmupHolder = WarmupHolder.new()
	holder.name = "CineluxWarmup"
	holder.scale = Vector3.ONE * 0.001
	if parent is Camera3D:
		holder.position = Vector3(0.0, 0.0, -0.6)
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
		var scene: PackedScene = _preset_scene(preset_name, parent)
		if scene == null:
			push_warning("Cinelux.warmup: preset not found: %s" % preset_name)
			continue
		var node: Node = scene.instantiate()
		if node is CineluxEffect3D:
			_warm_3d(node as CineluxEffect3D, holder)
		else:
			node.free()
			continue
		n += 1
	return n


static func park_warm_node(node: Node, at: Vector3) -> void:
	if node.get(&"target_point") != null:
		node.set(&"target_point", at + Vector3(0.002, 0.0, 0.0))
	for p: StringName in [&"ground_y", &"floor_y"]:
		if node.get(p) != null:
			node.set(p, at.y - 0.002)


static func park_warm_material(m: ShaderMaterial, at: Vector3) -> void:
	if m == null or m.shader == null:
		return
	var declared: Dictionary = {}
	for u: Dictionary in m.shader.get_shader_uniform_list():
		declared[u["name"]] = true
	var t: float = 0.001
	var values: Dictionary = {
		"em_origin": at,
		"em_x": Vector3(t, 0.0, 0.0),
		"em_y": Vector3(0.0, t, 0.0),
		"em_z": Vector3(0.0, 0.0, t),
		"ground_y": at.y - 0.002,
	}
	for k: String in values:
		if declared.has(k):
			m.set_shader_parameter(k, values[k])


static func _preset_scene(preset_name: String, parent: Node) -> PackedScene:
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


static func _warm_3d(fx: CineluxEffect3D, holder: Node3D) -> void:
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
	_start(fx)


static func _quiet(node: Node) -> void:
	var flags: Array[StringName] = [&"use_raycast", &"ground_from_raycast"]
	for p: StringName in flags:
		if node.get(p) != null:
			node.set(p, false)


static func _start(fx: Node) -> void:
	if fx.has_method(&"trigger"):
		fx.call(&"trigger")
	elif fx.has_method(&"play"):
		fx.call(&"play")
