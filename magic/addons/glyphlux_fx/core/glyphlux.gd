class_name Glyphlux
extends RefCounted
## Global settings and one-line helpers shared by every GLYPHLUX node. The free pack draws
## the dark school only; holy and arcane (and their palettes) are in the full pack.
##
##   Glyphlux.quality = Glyphlux.Quality.LOW
##   Glyphlux.default_palette(Glyphlux.School.DARK)
##   Glyphlux.warmup(camera)   # compile every shader behind a loading screen

enum Quality { LOW, MEDIUM, HIGH }
## The three magic schools. A plain Godot enum under Glyphlux (SPEC calls it GlyphluxSchool,
## but `@export var school: Glyphlux.School` is the native Godot spelling of the same thing).
enum School { HOLY, DARK, ARCANE }

## Version of the pack.
const VERSION: String = "1.0"
## Oldest Godot the pack runs on: major, minor.
const MIN_GODOT: Array[int] = [4, 4]
const PRESET_DIR_3D: String = "res://addons/glyphlux_fx/presets/3d/"
const SHADER_DIR: String = "res://addons/glyphlux_fx/shaders/"
const PALETTE_DIR: String = "res://addons/glyphlux_fx/palettes/"
## Frames a warm-up copy stays in the tree: more than one, so every layer is drawn at least once.
const WARMUP_FRAMES: int = 3
## renderer_gain() multiplier on Compatibility (see the ## above renderer_gain()).
const COMPAT_GAIN: float = 1.5

## Default quality for every effect whose own quality is set to DEFAULT.
static var quality: Quality = Quality.HIGH
static var _version_result: int = -1
static var _gain_result: float = -1.0
static var _palette_cache: Dictionary[String, GlyphluxPalette] = {}


## The throwaway node warmup() builds under: frees itself, and everything in it, after
## WARMUP_FRAMES frames.
class WarmupHolder extends Node3D:
	var frames_left: int = Glyphlux.WARMUP_FRAMES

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
			push_error("GLYPHLUX needs Godot %d.%d or newer (you have %s)" % [MIN_GODOT[0], MIN_GODOT[1], str(v["string"])])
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


## Brightness multiplier every ShaderMaterial's `glow_gain` must carry on top of the
## palette's own `emission`. The shader cannot branch on the renderer itself (there is no
## `#if` for that), so GDScript reads `rendering/renderer/rendering_method` once and hands the
## number down through a uniform instead. Probe step 0, section A: the same unshaded ALBEDO
## shell measured core_L 0.4479 on Forward+/Mobile but only 0.2950 on Compatibility
## (0.4479 / 0.2950 = 1.518) - Compatibility needs ~1.5x to read the same brightness.
## renderer_gain() for layers that are nearly opaque or half additive (a vein's line, core and
## halo): Compatibility blends in sRGB and lands those BRIGHTER, not darker - the knight's veins
## added 1.18x Forward+'s brightening there with no correction at all (step 2b second pass) -
## so they take 0.75 instead of 1.5 (0.85 left HOLY's gold lines at 1.28x, step 3: a bright
## colour gains more from sRGB blending than violet does).
static func renderer_gain_opaque() -> float:
	return 0.75 if renderer_gain() > 1.0 else 1.0


static func renderer_gain() -> float:
	if _gain_result < 0.0:
		# The renderer actually running, not the project setting: a --rendering-method on the
		# command line (every capture and test table does this) leaves the setting at its
		# default, and until step 2b the x1.5 was silently never applied under Compatibility.
		var method: String = RenderingServer.get_current_rendering_method()
		if method == "":
			method = str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "forward_plus"))
		_gain_result = COMPAT_GAIN if method == "gl_compatibility" else 1.0
	return _gain_result


static func school_name(s: School) -> String:
	match s:
		School.HOLY:
			return "HOLY"
		School.DARK:
			return "DARK"
	return "ARCANE"


## The .tres a node falls back to when it has no palette of its own. The free pack ships one,
## dark_violet, for every school (the full pack adds holy_gold and arcane_cyan).
static func default_palette(_s: School) -> GlyphluxPalette:
	var name: String = "dark_violet"
	if _palette_cache.has(name):
		return _palette_cache[name]
	var path: String = PALETTE_DIR + name + ".tres"
	var pal: GlyphluxPalette = load(path) as GlyphluxPalette
	_palette_cache[name] = pal
	return pal


## Builds every shader once under a throwaway node on a tiny quad, keeps it for
## WARMUP_FRAMES frames and frees it again, so Compatibility (and the Web, where a shader
## program links the first time it is drawn) has already paid that cost before the first
## real effect appears. Steps 3+ add the real presets here; for now this only forces every
## .gdshader in shaders/ (and the palette) to load and compile at least once.
static func warmup(node: Node) -> void:
	if node == null or not node.is_inside_tree():
		push_warning("Glyphlux.warmup: the node must be inside the tree")
		return
	check_version()
	default_palette(School.DARK)
	var holder: WarmupHolder = WarmupHolder.new()
	holder.name = "GlyphluxWarmup"
	holder.scale = Vector3.ONE * 0.0025
	if node is Camera3D:
		holder.position = Vector3(0.0, 0.0, -0.6)
	node.add_child(holder)
	var quad: ArrayMesh = GlyphluxMeshes.quad(Vector2(0.4, 0.4))
	for f: String in DirAccess.get_files_at(SHADER_DIR):
		if not f.ends_with(".gdshader"):
			continue
		var sh: Shader = load(SHADER_DIR + f) as Shader
		if sh == null:
			continue
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = sh
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = quad
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(mi)
