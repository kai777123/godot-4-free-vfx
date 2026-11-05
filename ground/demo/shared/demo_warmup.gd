class_name TerraluxDemoWarmup
extends Node
## Draws every TERRALUX shader once, tiny, right in front of the camera, a little at a time while
## the start card is up, and throws each piece away a few frames later. Demo only.
##
## Without this, the first slam in a browser build stalls for a second or two while the
## driver compiles the shader it has just been asked for. This is demo rule 1: no dead air.
##
## It used to build everything in one frame. In a browser that frame took 13 to 45 seconds the
## first time (a WebGL program per shader variant, measured 2026-10-17), and the page sat
## frozen on a black canvas until it was over. Now it is one job per frame, so the start card
## is up within a couple of seconds and stays alive while the rest compiles, with progress for
## the card to show. The first slot waits for the first job, so the effect behind the card is
## always ready first.
##
##   var w := TerraluxDemoWarmup.new()
##   w.camera = stage.camera          # leave null for a 2D-only scene
##   w.progress.connect(func(done, total): ...)
##   add_child(w)
##
## Two kinds of job, because they catch different things: every shader file gets one quad (so a
## shader added later can never be missed), and one preset per node type is built for real
## (so the meshes, the layer counts and the uniform sets are the ones the demo will use).

## done jobs, all jobs. Sent after every job and once more when the last piece is freed.
signal progress(done: int, total: int)
signal finished

const SHADER_DIR: String = "res://addons/terralux_fx/shaders/"
const P3: String = "res://addons/terralux_fx/presets/3d/"
const P2: String = "res://addons/terralux_fx/presets/2d/"
## One preset per 3D node type: between them they touch every 3D shader in the pack.
const WARM_3D: Array[String] = [
	"slam_dirt", "fissure_rip", "spikes_ring", "rubble_burst", "dust_puff",
	"footfall_dirt", "tracks_boots", "crack_open", "quake_tremor", "crumble_ledge",
]
## One preset per 2D node type, including a pixel_mode one (its own shader branch).
const WARM_2D: Array[String] = [
	"slam_2d", "slam_2d_pixel", "footfall_2d", "rubble_2d", "dust_2d", "spikes_2d",
]
## Frames each throwaway piece stays on screen. Three is enough for one draw of it.
const FRAMES: int = 4
## Frames to wait before the first job, so the start card is drawn before anything compiles.
const START_DELAY: int = 2
## The preset the first showcase slot fires. It goes first.
const FIRST_PRESET: String = "slam_stone"

var camera: Camera3D
## Leave off for the Lite demo, which ships no 2D node at all.
var do_2d: bool = true
## Frames to skip between jobs. 0 while the start card is up (nothing to watch, so go fast);
## the showcase raises it once the card closes, so the effect being watched is not choppy.
var gap_frames: int = 0

var _jobs: Array[Callable] = []
var _done: int = 0
var _frame: int = 0
var _last_job: int = -1000
## [piece, frame it was made]
var _live: Array = []
var _holder3: Node3D
var _small3: Node3D
var _layer: CanvasLayer
var _root2: Node2D


func _ready() -> void:
	if camera != null:
		# Parented to the camera, so it stays in view however the camera moves.
		_holder3 = Node3D.new()
		_holder3.name = "Warmup3D"
		_holder3.position = Vector3(0.0, 0.0, -0.6)
		camera.add_child(_holder3)
		# The presets at 1/400 of their size: a full-size slam 0.6 m in front of the lens filled
		# the first frames with a close-up of rock slabs, which the store GIFs and the QA clips
		# picked up as a stray frame (2026-10-14). A draw is a draw however few pixels it
		# covers, so the shaders still compile here.
		_small3 = Node3D.new()
		_small3.name = "Presets"
		_small3.scale = Vector3.ONE * 0.0025
		_holder3.add_child(_small3)
		_queue_3d()
	if do_2d:
		_layer = CanvasLayer.new()
		_layer.name = "Warmup2D"
		_layer.layer = -20
		add_child(_layer)
		_root2 = Node2D.new()
		_root2.position = Vector2(2.0, 2.0)
		_root2.scale = Vector2(0.01, 0.01)
		_layer.add_child(_root2)
		_queue_2d()


func _process(_delta: float) -> void:
	_frame += 1
	while not _live.is_empty():
		var entry: Array = _live[0]
		var started: int = entry[1]
		if _frame - started < FRAMES:
			break
		var held: Node = entry[0]
		held.queue_free()
		_live.pop_front()
	if _frame <= START_DELAY:
		return
	if _done < _jobs.size():
		if _frame - _last_job <= gap_frames:
			return
		_last_job = _frame
		_jobs[_done].call()
		_done += 1
		progress.emit(_done, _jobs.size())
		return
	if _live.is_empty():
		if _holder3 != null:
			_holder3.queue_free()
		if _layer != null:
			_layer.queue_free()
		finished.emit()
		queue_free()


func total() -> int:
	return _jobs.size()


func _keep(n: Node) -> void:
	_live.append([n, _frame])


func _queue_3d() -> void:
	# The preset the first slot fires goes first, so the showcase can build that slot as soon
	# as possible.
	_jobs.append(_preset.bind(_small3, P3, FIRST_PRESET))
	for f: String in DirAccess.get_files_at(SHADER_DIR):
		if f.ends_with(".gdshader") and not f.ends_with("_2d.gdshader"):
			_jobs.append(_shader_3d.bind(SHADER_DIR + f))
	for n: String in WARM_3D:
		if n != FIRST_PRESET:
			_jobs.append(_preset.bind(_small3, P3, n))


func _shader_3d(path: String) -> void:
	var sh: Shader = load(path) as Shader
	if sh == null:
		return
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(0.004, 0.004)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = quad
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = sh
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_holder3.add_child(mi)
	_keep(mi)


func _queue_2d() -> void:
	for f: String in DirAccess.get_files_at(SHADER_DIR):
		if f.ends_with("_2d.gdshader"):
			_jobs.append(_shader_2d.bind(SHADER_DIR + f))
	for n: String in WARM_2D:
		_jobs.append(_preset.bind(_root2, P2, n))


func _shader_2d(path: String) -> void:
	var sh: Shader = load(path) as Shader
	if sh == null:
		return
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	var mi: MeshInstance2D = MeshInstance2D.new()
	mi.mesh = quad
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = sh
	mi.material = m
	_root2.add_child(mi)
	_keep(mi)


## Builds one preset and triggers it. The copy is freed a few frames later, so nothing a
## warm-up started is still running when the first slot begins.
func _preset(parent: Node, dir: String, preset_name: String) -> void:
	var path: String = dir + preset_name + ".tscn"
	if not ResourceLoader.exists(path):
		return
	var scene: PackedScene = load(path) as PackedScene
	if scene == null:
		return
	var node: Node = scene.instantiate()
	parent.add_child(node)
	_keep(node)
	# No class names here: the Lite build ships this file as it is and has no 2D node class.
	if node.has_method("trigger"):
		node.call("trigger")
