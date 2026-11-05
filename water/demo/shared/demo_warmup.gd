class_name UndaluxDemoWarmup
extends Node
## Draws every UNDALUX shader once, tiny, right in front of the camera while the start card
## is still up, and then throws it all away. Demo only.
##
## Without this, the first effect in a browser build stalls for a second or two while the
## driver compiles the shader it has just been asked for. With it, the compiling happens
## behind the start card, which is the one moment a demo is allowed to be busy (the card
## says the first load takes about 20 seconds). This is demo rule 1: no dead air.
##
##   var w := UndaluxDemoWarmup.new()
##   w.camera = stage.camera          # leave null for a 2D-only scene
##   add_child(w)
##
## Two passes, because they catch different things: every shader file of the addon gets one
## quad (so a shader added later can never be missed), and one preset per node script is
## built for real (so the meshes, the layer counts and the uniform sets are the ones the demo
## will use). Both lists are read from the addon folder, never written down: the Lite pack
## ships fewer shaders and presets, and this same file then warms exactly those.
##
## The presets are built at 1/400 of their size: a full-size effect 0.6 m in front of the
## lens filled the first frames with a close-up (TERRALUX step 17: rock slabs in the store
## GIFs and the QA clips). A draw is a draw however few pixels it covers.
##
## Generated from WS/shared/demo_kit/demo_warmup.gd by tools/vfxpack/demo_kit_sync.py.

const DEMO_KIT_VERSION: int = 1
const SHADER_DIR: String = "res://addons/undalux_fx/shaders/"
const P3: String = "res://addons/undalux_fx/presets/3d/"
const P2: String = "res://addons/undalux_fx/presets/2d/"
## Frames the throwaway copies stay on screen. Three is enough for one draw of each.
const FRAMES: int = 4
## How small the 3D presets are drawn (TERRALUX step 17).
const PRESET_SCALE: float = 0.0025

var camera: Camera3D
## Leave off for a scene without 2D nodes (a Lite pack that ships none).
var do_2d: bool = true
## Preset names (no folder, no .tscn) to build in addition to the automatic one-per-script
## pick: a preset whose look takes a shader branch no other preset of its script does.
var extra_3d: Array[String] = []
var extra_2d: Array[String] = []
## Scenes from outside the addon the demo shows (PYROLUX's torch fire in the web build), built
## tiny with the presets.
var extra_scenes: Array[PackedScene] = []

var _frames: int = 0
var _holder3: Node3D
var _layer: CanvasLayer


func _ready() -> void:
	if camera != null:
		_warm_3d()
	if do_2d:
		_warm_2d()


func _process(_delta: float) -> void:
	_frames += 1
	if _frames < FRAMES:
		return
	if _holder3 != null:
		_holder3.queue_free()
	if _layer != null:
		_layer.queue_free()
	queue_free()


func _warm_3d() -> void:
	# Parented to the camera, so it stays in view however the camera moves. 30 m out, behind
	# the stage, like the progressive warm-up: at 0.6 m a jet copy threw one full-size burst of
	# spray over the statue in the first frames (10/20).
	_holder3 = Node3D.new()
	_holder3.name = "Warmup3D"
	_holder3.position = Vector3(0.0, 0.0, -30.0)
	camera.add_child(_holder3)
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(0.004, 0.004)
	var k: int = 0
	for sh: Shader in shaders(Shader.MODE_SPATIAL):
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = quad
		var m: ShaderMaterial = ShaderMaterial.new()
		m.shader = sh
		mi.material_override = m
		mi.position = Vector3(float(k) * 0.005, 0.0, 0.0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_holder3.add_child(mi)
		Undalux.park_warm_material(m, mi.global_position)
		k += 1
	var small: Node3D = Node3D.new()
	small.name = "Presets"
	small.scale = Vector3.ONE * PRESET_SCALE
	_holder3.add_child(small)
	_build_presets(small, P3, pick_presets(P3, extra_3d))
	for sc: PackedScene in extra_scenes:
		var node: Node = sc.instantiate()
		if &"fade_time" in node:
			node.set(&"fade_time", 0.0)
		small.add_child(node)


func _warm_2d() -> void:
	var names: Array[String] = pick_presets(P2, extra_2d)
	var list: Array[Shader] = shaders(Shader.MODE_CANVAS_ITEM)
	if names.is_empty() and list.is_empty():
		return
	_layer = CanvasLayer.new()
	_layer.name = "Warmup2D"
	_layer.layer = -20
	add_child(_layer)
	var root: Node2D = Node2D.new()
	root.position = Vector2(2.0, 2.0)
	root.scale = Vector2(0.01, 0.01)
	_layer.add_child(root)
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	for sh: Shader in list:
		var mi: MeshInstance2D = MeshInstance2D.new()
		mi.mesh = quad
		var m: ShaderMaterial = ShaderMaterial.new()
		m.shader = sh
		mi.material = m
		root.add_child(mi)
	_build_presets(root, P2, names)


## Every .gdshader of the addon (sub-folders too) whose mode is `mode`: spatial ones go on
## a 3D quad, canvas_item ones on a 2D quad. By mode, not by file name: a "_2d" in the
## name was the rule in one pack and not in the next.
static func shaders(mode: Shader.Mode) -> Array[Shader]:
	var out: Array[Shader] = []
	for path: String in _files(SHADER_DIR, ".gdshader", true):
		var sh: Shader = load(path) as Shader
		if sh != null and sh.get_mode() == mode:
			out.append(sh)
	return out


## One preset per node script (the first by name), and a second one for a script when a
## preset turns pixel_mode on (its own shader branch), plus `extra`. Read from the scene
## state, so nothing is instanced to choose.
static func pick_presets(dir: String, extra: Array[String]) -> Array[String]:
	var out: Array[String] = []
	var seen: Dictionary = {}
	for path: String in _files(dir, ".tscn", false):
		var scene: PackedScene = load(path) as PackedScene
		if scene == null:
			continue
		var key: String = _script_key(scene)
		if key == "" or seen.has(key):
			continue
		seen[key] = true
		out.append(path.get_file().get_basename())
	for n: String in extra:
		if not out.has(n):
			out.append(n)
	return out


static func _script_key(scene: PackedScene) -> String:
	var st: SceneState = scene.get_state()
	if st.get_node_count() == 0:
		return ""
	var script_path: String = ""
	var pixel: bool = false
	for i: int in st.get_node_property_count(0):
		var pname: StringName = st.get_node_property_name(0, i)
		if pname == &"script":
			var v: Variant = st.get_node_property_value(0, i)
			if v is Script:
				var s: Script = v
				script_path = s.resource_path
		elif pname == &"pixel_mode":
			pixel = st.get_node_property_value(0, i) == true
	if script_path == "":
		return ""
	return script_path + ("|pixel" if pixel else "")


## Sorted res:// paths under `dir` ending in `ext`. ResourceLoader.list_directory (4.4+)
## sees the files of an exported build, where a scene is stored as "x.tscn.remap"; the
## DirAccess fallback strips that suffix itself.
static func _files(dir: String, ext: String, recurse: bool) -> Array[String]:
	var out: Array[String] = []
	var names: PackedStringArray = PackedStringArray()
	if ResourceLoader.has_method(&"list_directory"):
		names = ResourceLoader.call(&"list_directory", dir)
	else:
		for f: String in DirAccess.get_files_at(dir):
			names.append(f.trim_suffix(".remap"))
		for d: String in DirAccess.get_directories_at(dir):
			names.append(d + "/")
	for f: String in names:
		if f.ends_with("/"):
			if recurse:
				out.append_array(_files(dir + f, ext, true))
			continue
		if f.ends_with(ext):
			out.append(dir + f)
	out.sort()
	return out


## Builds each preset once, at once (fade_time 0) and fires it. The copies are freed with
## their holder, so nothing a warm-up started is still running when the first slot begins.
func _build_presets(parent: Node, dir: String, names: Array[String]) -> void:
	for n: String in names:
		var path: String = dir + n + ".tscn"
		if not ResourceLoader.exists(path):
			continue
		var scene: PackedScene = load(path) as PackedScene
		if scene == null:
			continue
		var node: Node = scene.instantiate()
		if &"fade_time" in node:
			node.set(&"fade_time", 0.0)
		Undalux._quiet(node)
		# Parked before it enters the tree: a jet works out its first spray from target_point in
		# _ready, so parking afterwards left one full-size burst at the default target.
		if parent is Node3D:
			Undalux.park_warm_node(node, (parent as Node3D).global_position)
		parent.add_child(node)
		if node.has_method(&"trigger"):
			node.call(&"trigger")
