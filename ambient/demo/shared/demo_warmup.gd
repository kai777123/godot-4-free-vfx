class_name AtmoluxDemoWarmup
extends Node
## Draws every ATMOLUX shader once, tiny, right in front of the camera while the start
## card is still up, and then throws it all away. Demo only.
##
## Without this, the first shaft in a browser build stalls for a second or two while the
## driver compiles the shader it has just been asked for. With it, the compiling happens
## behind the start card, which is the one moment a demo is allowed to be busy (the card
## says the first load takes about 20 seconds). This is demo rule 1: no dead air.
##
##   var w := AtmoluxDemoWarmup.new()
##   w.camera = stage.camera
##   add_child(w)
##
## Two passes, because they catch different things: every shader file gets one quad (so a
## shader added later can never be missed), and one preset per node type is built for real
## (so the meshes, the layer counts and the uniform sets are the ones the demo will use).
##
## This is the Lite cut: the full pack warms eleven 3D presets and six 2D ones here.

const SHADER_DIR: String = "res://addons/atmolux_fx/shaders/"
const P3: String = "res://addons/atmolux_fx/presets/3d/"
## The one node type Lite ships. It touches every shader in the Lite pack.
const WARM_3D: Array[String] = ["fireflies_meadow"]
## Frames the throwaway copies stay on screen. Three is enough for one draw of each.
const FRAMES: int = 4

var camera: Camera3D

var _frames: int = 0
var _holder3: Node3D


func _ready() -> void:
	if camera != null:
		_warm_3d()


func _process(_delta: float) -> void:
	_frames += 1
	if _frames < FRAMES:
		return
	if _holder3 != null:
		_holder3.queue_free()
	queue_free()


func _warm_3d() -> void:
	# Parented to the camera, so it stays in view however the camera moves.
	_holder3 = Node3D.new()
	_holder3.name = "Warmup3D"
	_holder3.position = Vector3(0.0, 0.0, -0.6)
	camera.add_child(_holder3)
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(0.004, 0.004)
	var k: int = 0
	for f: String in DirAccess.get_files_at(SHADER_DIR):
		if not f.ends_with(".gdshader") or f.contains("_2d"):
			continue
		var sh: Shader = load(SHADER_DIR + f) as Shader
		if sh == null:
			continue
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = quad
		var m: ShaderMaterial = ShaderMaterial.new()
		m.shader = sh
		mi.material_override = m
		mi.position = Vector3(float(k) * 0.005, 0.0, 0.0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_holder3.add_child(mi)
		k += 1
	# The presets at 1/400 of their size: a full-size shaft 0.6 m in front of the lens
	# would fill the first frames with light. A draw is a draw however few pixels it
	# covers, so the shaders still compile here.
	var small: Node3D = Node3D.new()
	small.name = "Presets"
	small.scale = Vector3.ONE * 0.0025
	_holder3.add_child(small)
	_build_presets(small, P3, WARM_3D)


## Builds each preset once; every preset autoplays, so it draws on its first frame. The
## copies are freed with their holder, so nothing a warm-up started is still running
## when the first slot begins.
func _build_presets(parent: Node, dir: String, names: Array[String]) -> void:
	for n: String in names:
		var path: String = dir + n + ".tscn"
		if not ResourceLoader.exists(path):
			continue
		var scene: PackedScene = load(path) as PackedScene
		if scene == null:
			continue
		var node: Node = scene.instantiate()
		var e3: AtmoluxEffect3D = node as AtmoluxEffect3D
		if e3 != null:
			e3.fade_time = 0.0
		parent.add_child(node)
