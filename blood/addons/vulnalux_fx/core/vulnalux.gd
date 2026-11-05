@tool
class_name Vulnalux
extends RefCounted
## Global settings shared by every VULNALUX node. The free pack is the bloodless hit: sparks,
## dust and chips where a hit lands, nothing that stays. The full pack adds the wounds that stay
## on the body, the blood, the drips and the pools on the floor.
##
##   Vulnalux.quality = Vulnalux.Quality.LOW
##
## Also: the palette (default_palette), the Compatibility correction (renderer_gain) and
## warmup(), which draws every shader once so the first real hit does not stall.

enum Quality { LOW, MEDIUM, HIGH }
## Per-node override of the global blood switch (the free pack draws no blood whatever it says).
enum BloodMode { DEFAULT, ON, OFF }

## Version of the pack.
const VERSION: String = "1.0"
## Oldest Godot the pack runs on: major, minor.
const MIN_GODOT: Array[int] = [4, 4]
const PRESET_DIR_3D: String = "res://addons/vulnalux_fx/presets/3d/"
const SHADER_DIR: String = "res://addons/vulnalux_fx/shaders/"
const PALETTE_DIR: String = "res://addons/vulnalux_fx/palettes/"
## The palette the free pack ships (the full pack has four bloods and four bloodless ones).
const PALETTES: Array[String] = ["spark"]
## Emission multiplier under Compatibility. Step 1 probe (log/step_01_trials.md section 3)
## measures it; the lit blood itself needs none because every shader works in linear light.
const COMPAT_GAIN: float = 1.0
## Frames warmup()'s throwaway node lives.
const WARMUP_FRAMES: int = 3

## Default quality for every effect whose own quality is set to DEFAULT.
static var quality: Quality = Quality.HIGH
## The full pack's global blood switch. The free pack has no blood: every node draws sparks and
## dust whatever this says.
static var blood: bool = true
static var _version_result: int = -1
static var _gain_result: float = -1.0
static var _palette_cache: Dictionary = {}


## The throwaway node warmup() builds under; frees itself after WARMUP_FRAMES frames.
class WarmupHolder extends Node3D:
	var frames_left: int = Vulnalux.WARMUP_FRAMES

	func _process(_delta: float) -> void:
		frames_left -= 1
		if frames_left <= 0:
			queue_free()


## True when the engine is new enough for the pack. Every effect calls it as it enters the
## tree; on an older Godot it push_error()s one readable line.
static func check_version() -> bool:
	if _version_result < 0:
		var v: Dictionary = Engine.get_version_info()
		var major: int = v.get("major", 0)
		var minor: int = v.get("minor", 0)
		var ok: bool = major > MIN_GODOT[0] or (major == MIN_GODOT[0] and minor >= MIN_GODOT[1])
		if not ok:
			push_error("VULNALUX needs Godot %d.%d or newer (you have %s)" % [MIN_GODOT[0], MIN_GODOT[1], str(v["string"])])
		_version_result = 1 if ok else 0
	return _version_result == 1


## Whether a node with this blood_mode draws blood right now: never in the free pack.
static func blood_on(_mode: BloodMode) -> bool:
	return false


## Element count multiplier for a quality level.
static func quality_factor(q: Quality) -> float:
	match q:
		Quality.LOW:
			return 0.4
		Quality.MEDIUM:
			return 0.7
	return 1.0


## Emission multiplier for the renderer actually running (not the project setting: a
## --rendering-method on the command line leaves the setting at its default).
static func renderer_gain() -> float:
	if _gain_result < 0.0:
		var method: String = RenderingServer.get_current_rendering_method()
		if method == "":
			method = str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "forward_plus"))
		_gain_result = COMPAT_GAIN if method == "gl_compatibility" else 1.0
	return _gain_result


## The palette, made in code and cached. The free pack has one, spark (the bloodless hit's warm
## sparks), and gives it for every name; the full pack adds the bloods and the dust, ink and oil
## looks.
static func default_palette(_palette_name: String) -> VulnaluxPalette:
	if _palette_cache.has("spark"):
		var cached: VulnaluxPalette = _palette_cache["spark"]
		return cached
	var p: VulnaluxPalette = VulnaluxPalette.new()
	p.resource_name = "spark"
	# Step 7: the halo and the light lean amber, not red (the hue window a red reads in is
	# 345..10 deg).
	p.set_colors(Color(0.32, 0.3, 0.29), Color(0.1, 0.09, 0.085), Color(0.05, 0.045, 0.04),
		Color(1.0, 0.93, 0.75), Color(1.0, 0.52, 0.12), Color(0.7, 0.26, 0.04), Color(1.0, 0.8, 0.55))
	p.blood = false
	_palette_cache["spark"] = p
	return p


## The palette a node draws with: a palette of your own that is marked bloodless stays as it is,
## anything else becomes spark.
static func bloodless_of(p: VulnaluxPalette) -> VulnaluxPalette:
	if p == null or p.blood:
		return default_palette("spark")
	return p


## Draws every shader in shaders/ once on a tiny quad under `node` (a Camera3D or any node in
## the tree) and frees it after WARMUP_FRAMES frames, so the first real hit does not wait for
## a shader compile (Compatibility and the Web compile on first draw).
static func warmup(node: Node) -> void:
	if node == null or not node.is_inside_tree():
		push_warning("Vulnalux.warmup: the node must be inside the tree")
		return
	check_version()
	var holder: WarmupHolder = WarmupHolder.new()
	holder.name = "VulnaluxWarmup"
	holder.scale = Vector3.ONE * 0.0025
	if node is Camera3D:
		holder.position = Vector3(0.0, 0.0, -0.6)
	node.add_child(holder)
	var quad: ArrayMesh = VulnaluxMeshes.quad(Vector2(0.4, 0.4))
	for f: String in DirAccess.get_files_at(SHADER_DIR):
		var file: String = f.trim_suffix(".remap")
		if not file.ends_with(".gdshader"):
			continue
		var sh: Shader = load(SHADER_DIR + file) as Shader
		if sh == null:
			continue
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = sh
		if sh.get_mode() != Shader.MODE_SPATIAL:
			continue
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = quad
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(mi)
