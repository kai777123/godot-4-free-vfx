extends Node3D
## NIMBLUX demo set (studio rollout, 2026-11-01): the shared kit's studio (NimbluxDemoStage,
## LOOK_STUDIO: a dark satin sweep, a soft key, a cool rim) with a small weather set on it, so the
## weather has something to act on:
##   - two white mannequins, one out in the open and one under a parasol (NimbluxShelter3D goes
##     under the parasol in the full demo: no rain there);
##   - a round stone plinth, a bed of grass that bends with the wind, two street lamps;
##   - wetness: the floor turns dark and mirror-glossy, the open figure and the props glossier;
##   - snow: drifts rise out of the floor, and snow settles on every upward face (the heads and
##     shoulders, the parasol, the plinth, the lamp heads, the grass tips).
## It replaces the village of 1.0-1.0.3 (demo/shared/demo_stage.gd then, kept in
## _old/demo_1.0.3_own_stage). Everything lit draws with the kit's one prop shader except the grass
## (demo_grass.gdshader), and every mesh is handed to the kit stage (adopt), so the browser's first
## visit compiles them in the kit's warm-up, out of sight.
##
## The calls the demos make: set_view(), set_mood(), set_lamps(), wetness, snow_cover, wind,
## camera, environment, sun, is_lite(), kit (the NimbluxDemoStage, for the warm-up).
## This script uses no full-pack class, so the Lite demo ships it too.

const GRASS_SHADER: Shader = preload("res://demo/shared/demo_grass.gdshader")
## Marks that a demo stage has been made in this page (the first visit is over after that).
const VISITED_META: StringName = &"nimblux_demo_stage_seen"

## Where the parasol stands (the full demo puts a NimbluxShelter3D under it).
const PARASOL_AT: Vector3 = Vector3(-1.55, 0.0, 0.1)
const PARASOL_R: float = 1.15
const PARASOL_H: float = 2.35
## The figure out in the open.
const FIGURE_AT: Vector3 = Vector3(0.75, 0.0, 0.55)
const PLINTH_AT: Vector3 = Vector3(2.35, 0.0, -0.75)
const GRASS_AT: Vector3 = Vector3(0.15, 0.0, -1.05)
const GRASS_R: float = 1.05
const LAMPS_AT: Array[Vector3] = [Vector3(-3.3, 0.0, -1.35), Vector3(3.6, 0.0, -1.7)]

const SNOW_COLOR: Color = Color(0.74, 0.76, 0.8)
const FLOOR_C: Color = Color(0.11, 0.11, 0.12)

## Studio light per mood: key / rim / halo energy as a share of the kit's, their colours, the
## ambient colour as a share of the kit's, the lamps, and the sun (hidden in the studio; a storm
## shows it, nearly black, for the lightning to flash it). "sunkey" > 0: the studio's spot and omni
## lights are put out and the sun is the key instead, at that energy - NimbluxFog3D draws a halo
## round every omni and spot light in the scene, and the studio's big key spot then filled the
## frame with a pale glow; a directional light gets none, so only the street lamps glow in the fog.
## "floor": the sweep's colour for that mood (a lighter floor for the cloud shadows).
const MOODS: Dictionary = {
	"overcast": {"key": 0.85, "key_c": Color(0.93, 0.96, 1.0), "rim": 1.0, "halo": 1.0, "halo_c": Color(0.5, 0.56, 0.7), "amb": 1.0, "lamps": false, "sun": 0.0},
	"storm": {"key": 0.42, "key_c": Color(0.74, 0.82, 1.0), "rim": 1.25, "halo": 0.55, "halo_c": Color(0.36, 0.42, 0.6), "amb": 0.7, "lamps": true, "sun": 0.02},
	"dusk": {"key": 0.8, "key_c": Color(1.0, 0.72, 0.5), "rim": 0.9, "halo": 1.3, "halo_c": Color(0.78, 0.48, 0.42), "amb": 0.8, "lamps": true, "sun": 0.0, "sunkey": 0.75},
	"dawn": {"key": 0.8, "key_c": Color(1.0, 0.9, 0.82), "rim": 0.9, "halo": 1.1, "halo_c": Color(0.62, 0.62, 0.72), "amb": 0.9, "lamps": true, "sun": 0.0, "sunkey": 0.7},
	"day": {"key": 1.05, "key_c": Color(1.0, 0.96, 0.9), "rim": 1.0, "halo": 1.0, "halo_c": Color(0.5, 0.58, 0.74), "amb": 1.1, "lamps": false, "sun": 0.0, "sunkey": 1.1},
	"sunny": {"key": 0.0, "key_c": Color(1.0, 0.96, 0.9), "rim": 0.0, "halo": 0.0, "halo_c": Color(0.5, 0.58, 0.74), "amb": 1.3, "lamps": false, "sun": 0.0, "sunkey": 1.7, "floor": Color(0.3, 0.3, 0.31)},
	"desert": {"key": 1.0, "key_c": Color(1.0, 0.82, 0.6), "rim": 0.8, "halo": 1.4, "halo_c": Color(0.86, 0.62, 0.4), "amb": 1.0, "lamps": false, "sun": 0.0},
	"blue_hour": {"key": 0.22, "key_c": Color(0.6, 0.7, 1.0), "rim": 0.9, "halo": 0.55, "halo_c": Color(0.26, 0.32, 0.62), "amb": 0.55, "lamps": true, "sun": 0.0, "sunkey": 0.24},
	"night": {"key": 0.1, "key_c": Color(0.55, 0.65, 0.95), "rim": 0.7, "halo": 0.3, "halo_c": Color(0.2, 0.24, 0.45), "amb": 0.4, "lamps": true, "sun": 0.0, "sunkey": 0.08},
}

## Ground wetness 0..1 (the floor darker and glossier, the open figure and the props glossier).
var wetness: float = 0.0
## Set wetness at once (no 3 s fade), e.g. when a demo scene starts already wet.
func snap_wetness(w: float) -> void:
	wetness = w
	_wet_smooth = w
## Snow 0..1: drifts rise from the floor, snow on every upward face.
var snow_cover: float = 0.0
## The wind the grass bends with (the full demo passes NimbluxWeatherState.wind).
var wind: Vector3 = Vector3.ZERO
## The parasol keeps the figure under it dry (0 = as wet as the open one).
var sheltered: bool = true

var kit: NimbluxDemoStage
var camera: Camera3D
var environment: Environment
var world_environment: WorldEnvironment
var sun: DirectionalLight3D
var lamps: Array[OmniLight3D] = []
var set_root: Node3D
## The planter of grass (hidden unless a scene shows it: show_grass).
var grass_root: Node3D

var _key_base: float = 40.0
var _rim: Light3D
var _halo: Light3D
var _rim_base: float = 13.0
var _halo_base: float = 5.0
var _amb_color: Color = Color(0.6, 0.63, 0.7)
var _sun_energy: float = 0.0
var _floor_mat: ShaderMaterial
var _floor_c: Color = FLOOR_C
var _floor_rough: float = 0.32
## [material, side colour, roughness, wets (0..1), snows]
var _wet_mats: Array = []
var _open_mat: ShaderMaterial
var _dry_mat: ShaderMaterial
var _grass_mat: ShaderMaterial
var _drifts: MeshInstance3D
var _globe_mat: ShaderMaterial
var _lamps_on: bool = false
var _wet_smooth: float = 0.0
var _time: float = 0.0
var _mood_name: String = "overcast"
## The mannequin with face kinds, per kit mesh (made once).
static var _kinds_cache: Dictionary = {}


func _ready() -> void:
	kit = NimbluxDemoStage.new()
	kit.name = "Studio"
	kit.lite_start = _first_visit()
	# Studio rollout: the studio from the first frame (no courtyard is built, kit 13).
	kit.look = NimbluxDemoStage.LOOK_STUDIO
	kit.glow = true
	add_child(kit)
	environment = kit.environment
	for c: Node in kit.get_children():
		if c is WorldEnvironment:
			world_environment = c
	environment.glow_intensity = 0.45
	environment.glow_hdr_threshold = 1.0
	sun = kit.sun
	camera = kit.aim_camera(Vector3(0.0, 1.6, 7.5), Vector3(0.0, 1.0, 0.0), 50.0)
	camera.far = 200.0
	_floor_mat = kit._studio_mat
	if kit.studio_key != null:
		_key_base = kit.studio_key.light_energy
	_rim = kit.get_node_or_null("Studio/Rim") as Light3D
	_halo = kit.get_node_or_null("Studio/Halo") as Light3D
	if _rim != null:
		_rim_base = _rim.light_energy
	if _halo != null:
		_halo_base = _halo.light_energy
	_amb_color = environment.ambient_light_color
	_build_set()
	set_mood("overcast")


func _process(delta: float) -> void:
	_time += delta
	_wet_smooth = move_toward(_wet_smooth, wetness, delta * 0.35)
	_apply_weather()
	# The kit lets every waiting light in when its first-visit mode ends; the lamps follow the mood.
	var lit: bool = _lamps_on and not kit.is_lite()
	for l: OmniLight3D in lamps:
		if l.visible != lit:
			l.visible = lit


## The camera at `pos` looking at `look` (fov 50 by default: the studio's lens).
func set_view(pos: Vector3, look: Vector3, fov: float = 50.0) -> void:
	camera.fov = fov
	var dir: Vector3 = look - pos
	if dir.length_squared() < 0.000001:
		return
	camera.transform = Transform3D(Basis.looking_at(dir, Vector3.UP), pos)


func set_mood(mood: String) -> void:
	if not MOODS.has(mood):
		return
	_mood_name = mood
	kit.set_look(NimbluxDemoStage.LOOK_STUDIO)
	var m: Dictionary = MOODS[mood]
	var key_k: float = m["key"]
	var key_c: Color = m["key_c"]
	var rim_k: float = m["rim"]
	var halo_k: float = m["halo"]
	var halo_c: Color = m["halo_c"]
	var amb_k: float = m["amb"]
	var lamps_on: bool = m["lamps"]
	var sun_e: float = m["sun"]
	var sunkey: float = m.get("sunkey", 0.0)
	_floor_c = m.get("floor", FLOOR_C)
	var spots: bool = sunkey <= 0.0
	if kit.studio_key != null:
		kit.studio_key.light_energy = _key_base * key_k
		kit.studio_key.light_color = key_c
		kit.studio_key.visible = spots
	if _rim != null:
		_rim.light_energy = _rim_base * rim_k
		_rim.visible = spots
	if _halo != null:
		_halo.light_energy = _halo_base * halo_k
		_halo.light_color = halo_c
		_halo.visible = spots
	environment.ambient_light_color = _amb_color * amb_k
	_sun_energy = sunkey if not spots else sun_e
	sun.visible = _sun_energy > 0.0
	sun.light_energy = _sun_energy
	if not spots:
		# The key's place: from the front left, a little higher than the studio's spot.
		sun.light_color = key_c
		sun.rotation_degrees = Vector3(-40.0, -38.0, 0.0)
	else:
		# The storm's flash: from high up, cold.
		sun.light_color = Color(0.78, 0.84, 1.0)
		sun.rotation_degrees = Vector3(-52.0, -30.0, 0.0)
	sun.directional_shadow_max_distance = 24.0
	set_lamps(lamps_on)


## The current mood's name.
func mood() -> String:
	return _mood_name


## The studio's own lights (key, rim, halo) times `k`, e.g. dimmed by a weather's darkness.
func set_light_level(k: float) -> void:
	var m: Dictionary = MOODS[_mood_name]
	var key_k: float = m["key"]
	var rim_k: float = m["rim"]
	var halo_k: float = m["halo"]
	if kit.studio_key != null:
		kit.studio_key.light_energy = _key_base * key_k * k
	if _rim != null:
		_rim.light_energy = _rim_base * rim_k * lerpf(0.6, 1.0, k)
	if _halo != null:
		_halo.light_energy = _halo_base * halo_k * k


func set_lamps(on: bool) -> void:
	_lamps_on = on
	for l: OmniLight3D in lamps:
		l.visible = on and not kit.is_lite()
	_globe_mat.set_shader_parameter("col", Color(1.0, 0.82, 0.55) if on else Color(0.42, 0.4, 0.37))
	_globe_mat.set_shader_parameter("glow", 1.0 if on else 0.0)


func is_lite() -> bool:
	return kit.is_lite()


func show_grass(on: bool) -> void:
	grass_root.visible = on
	grass_root.scale = Vector3.ONE
	grass_root.position = Vector3.ZERO


## Browser first visit, after the warm-up: draws the grass bed tiny in front of the lens for a
## few frames so its shader is compiled before a wind scene needs it.
func warm_grass() -> void:
	if grass_root.visible:
		return
	grass_root.visible = true
	grass_root.scale = Vector3.ONE * 0.001
	grass_root.global_position = camera.global_transform * Vector3(0.0, 0.0, -0.6)
	for i: int in 4:
		await get_tree().process_frame
	if grass_root.scale.x < 0.5:
		show_grass(false)


func _first_visit() -> bool:
	# Only the showcase scene runs the warm-up that ends the quick look (not the Lite demo or others).
	var cur: Node = get_tree().current_scene
	if cur == null or not cur.scene_file_path.ends_with("showcase.tscn"):
		return false
	if Engine.has_meta(VISITED_META):
		return false
	Engine.set_meta(VISITED_META, true)
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.has("--nowarm") or not (OS.has_feature("web") or args.has("--webwarm")):
		return false
	for a: String in args:
		if a.begins_with("--slot=") or ["--hold", "--quick", "--autotest", "--noui"].has(a):
			return false
	return true


# ------------------------------------------------------------------ weather on the set

func _apply_weather() -> void:
	var w: float = _wet_smooth
	var s: float = clampf(snow_cover, 0.0, 1.0)
	# Wet floor: darker and close to a mirror (SSR in Forward+; the kit makes it glossier
	# still where there is none). Snow takes the gloss away again.
	var wet_floor: float = w * (1.0 - s * 0.8)
	_floor_mat.set_shader_parameter("side_color", _floor_c.lerp(Color(0.055, 0.058, 0.066), wet_floor))
	_floor_mat.set_shader_parameter("roughness", lerpf(_floor_rough, 0.05, wet_floor))
	for e: Array in _wet_mats:
		var m: ShaderMaterial = e[0]
		var side: Color = e[1]
		var rough: float = e[2]
		var wets: float = e[3]
		var snows: bool = e[4]
		var k: float = w * wets
		if m == _dry_mat and sheltered:
			k *= 0.1
		var c: Color = side.darkened(0.22 * k)
		m.set_shader_parameter("side_color", c)
		m.set_shader_parameter("under_color", c)
		m.set_shader_parameter("roughness", lerpf(rough, minf(rough, 0.1), k))
		var cover: float = s if snows and not (m == _dry_mat and sheltered) else 0.0
		m.set_shader_parameter("top_color", c.lerp(SNOW_COLOR, smoothstep(0.0, 0.6, cover)))
	_grass_mat.set_shader_parameter("wind", wind)
	_grass_mat.set_shader_parameter("time", _time)
	_grass_mat.set_shader_parameter("snow_cover", s)
	# The drifts come up out of the floor: their crests first, as patches, then a blanket.
	_drifts.visible = s > 0.01
	_drifts.position.y = lerpf(-0.11, 0.0, smoothstep(0.0, 1.0, s))


# ------------------------------------------------------------------ the set

func _build_set() -> void:
	set_root = Node3D.new()
	set_root.name = "WeatherSet"
	add_child(set_root)
	# The figures: the kit's white mannequin, with face kinds from the normals so snow settles on
	# the head, the shoulders and the feet (the prop shader's top colour).
	var white: ShaderMaterial = NimbluxDemoFigure.white_material()
	_open_mat = white.duplicate() as ShaderMaterial
	_dry_mat = white.duplicate() as ShaderMaterial
	var fig_side: Color = Color(0.76, 0.78, 0.81)
	_wet_mats.append([_open_mat, fig_side, 0.35, 1.0, true])
	_wet_mats.append([_dry_mat, fig_side, 0.35, 1.0, true])
	_figure(FIGURE_AT, -0.35, _open_mat)
	_figure(PARASOL_AT + Vector3(0.05, 0.0, 0.1), 0.3, _dry_mat)
	_parasol(PARASOL_AT)
	_plinth(PLINTH_AT)
	grass_root = Node3D.new()
	grass_root.name = "GrassBed"
	add_child(grass_root)
	_grass_bed(GRASS_AT)
	_globe_mat = NimbluxDemoProps.glow_material(Color(1.0, 0.82, 0.55))
	for p: Vector3 in LAMPS_AT:
		_lamp(p)
	_drift_sheet()
	kit.adopt(set_root)
	# The grass bed is not handed to the kit stage: its own lit shader would add one more hidden
	# compile (about 4.6 s headless) before the first scene of the browser demo, which has no
	# grass. It shows in the wind scenes (show_grass) and is compiled after the warm-up
	# (warm_grass).
	grass_root.visible = false


func _figure(at: Vector3, yaw: float, mat: ShaderMaterial) -> MeshInstance3D:
	var mi: MeshInstance3D = NimbluxDemoFigure.mannequin(set_root, at, yaw, mat)
	mi.mesh = _kinds_from_normals(mi.mesh as ArrayMesh, 0.62)
	return mi


## A copy of `m` whose UV2.y (the kit's face kind) is 0 (top) where the normal points up.
func _kinds_from_normals(m: ArrayMesh, up: float) -> ArrayMesh:
	if _kinds_cache.has(m):
		var hit: ArrayMesh = _kinds_cache[m]
		return hit
	var arrays: Array = m.surface_get_arrays(0)
	var nrm: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uv2: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	if uv2.size() != nrm.size():
		uv2.resize(nrm.size())
	for i: int in nrm.size():
		uv2[i] = Vector2(uv2[i].x, 0.0 if nrm[i].y > up else 1.0)
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	var out: ArrayMesh = ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_kinds_cache[m] = out
	return out


func _prop_mat(c: Color, rough: float, wets: float, snows: bool = true) -> ShaderMaterial:
	var m: ShaderMaterial = NimbluxDemoProps.flat_material(c, rough, 0.0, 0.04)
	_wet_mats.append([m, c, rough, wets, snows])
	return m


## A parasol: one smooth surface of revolution for the canopy (a shallow dome with a thin rolled
## edge) and a slim pole with a finial; NimbluxShelter3D goes under it in the full demo.
func _parasol(at: Vector3) -> void:
	var b: NimbluxDemoProps.Builder = NimbluxDemoProps.Builder.new()
	var top: PackedVector2Array = PackedVector2Array()
	var under: PackedVector2Array = PackedVector2Array()
	var steps: int = 14
	for i: int in steps + 1:
		var t: float = float(i) / float(steps)
		var r: float = PARASOL_R * (1.0 - t)
		var y: float = PARASOL_H - 0.42 * pow(1.0 - t, 1.7) + 0.0
		top.append(Vector2(maxf(r, 0.0), y))
	for i: int in steps + 1:
		var t: float = float(i) / float(steps)
		var r: float = maxf(PARASOL_R * t, 0.03)
		var y: float = PARASOL_H - 0.035 - 0.42 * pow(t, 1.7)
		under.append(Vector2(r, y))
	b.lathe(top, 40, Vector3.ZERO, 50.0)
	b.lathe(under, 40, Vector3.ZERO, 50.0)
	# The rolled edge joins the two.
	b.lathe(PackedVector2Array([Vector2(PARASOL_R, PARASOL_H - 0.035 - 0.42), Vector2(PARASOL_R + 0.012, PARASOL_H - 0.4385), Vector2(PARASOL_R, PARASOL_H - 0.42)]), 40, Vector3.ZERO, 80.0)
	var canopy: MeshInstance3D = MeshInstance3D.new()
	canopy.name = "Canopy"
	canopy.mesh = b.mesh()
	canopy.material_override = _prop_mat(Color(0.2, 0.25, 0.36), 0.55, 0.8)
	canopy.position = at
	set_root.add_child(canopy)
	var p: NimbluxDemoProps.Builder = NimbluxDemoProps.Builder.new()
	p.lathe(PackedVector2Array([Vector2(0.11, 0.0), Vector2(0.12, 0.02), Vector2(0.1, 0.05), Vector2(0.03, 0.07),
		Vector2(0.022, 0.12), Vector2(0.018, PARASOL_H + 0.02), Vector2(0.03, PARASOL_H + 0.06), Vector2(0.0, PARASOL_H + 0.11)]), 16, Vector3.ZERO, 50.0)
	var pole: MeshInstance3D = MeshInstance3D.new()
	pole.name = "Pole"
	pole.mesh = p.mesh()
	pole.material_override = _prop_mat(Color(0.16, 0.16, 0.17), 0.3, 1.0)
	pole.position = at
	set_root.add_child(pole)


## A round stone plinth (one surface of revolution: a base, a slightly tapered drum, a cap).
func _plinth(at: Vector3) -> void:
	var b: NimbluxDemoProps.Builder = NimbluxDemoProps.Builder.new()
	b.lathe(PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.42, 0.0), Vector2(0.44, 0.03), Vector2(0.44, 0.1),
		Vector2(0.38, 0.14), Vector2(0.34, 0.18), Vector2(0.31, 0.78), Vector2(0.36, 0.82), Vector2(0.4, 0.86),
		Vector2(0.4, 0.92), Vector2(0.37, 0.95), Vector2(0.0, 0.95)]), 36, Vector3.ZERO, 35.0)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Plinth"
	mi.mesh = b.mesh()
	mi.material_override = _prop_mat(Color(0.46, 0.45, 0.43), 0.7, 0.9)
	mi.position = at
	set_root.add_child(mi)


## A street lamp: a slim post (one surface of revolution) with a glass globe that glows when the
## lamps are on, and its light.
func _lamp(at: Vector3) -> void:
	var b: NimbluxDemoProps.Builder = NimbluxDemoProps.Builder.new()
	b.lathe(PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.15, 0.0), Vector2(0.16, 0.04), Vector2(0.12, 0.1),
		Vector2(0.075, 0.22), Vector2(0.055, 0.5), Vector2(0.045, 2.85), Vector2(0.07, 2.92), Vector2(0.11, 2.96),
		Vector2(0.11, 3.0), Vector2(0.0, 3.0)]), 20, Vector3.ZERO, 40.0)
	var post: MeshInstance3D = MeshInstance3D.new()
	post.name = "LampPost"
	post.mesh = b.mesh()
	post.material_override = _prop_mat(Color(0.13, 0.13, 0.14), 0.35, 1.0)
	post.position = at
	set_root.add_child(post)
	var g: NimbluxDemoProps.Builder = NimbluxDemoProps.Builder.new()
	g.ellipsoid(Vector3(0.0, 3.17, 0.0), Vector3(0.16, 0.18, 0.16), 20, 12)
	var globe: MeshInstance3D = MeshInstance3D.new()
	globe.name = "Globe"
	globe.mesh = g.mesh()
	globe.material_override = _globe_mat
	globe.position = at
	globe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	set_root.add_child(globe)
	var cap: NimbluxDemoProps.Builder = NimbluxDemoProps.Builder.new()
	cap.lathe(PackedVector2Array([Vector2(0.06, 3.3), Vector2(0.15, 3.33), Vector2(0.13, 3.38), Vector2(0.04, 3.43), Vector2(0.0, 3.44)]), 20, Vector3.ZERO, 50.0)
	var hood: MeshInstance3D = MeshInstance3D.new()
	hood.name = "LampCap"
	hood.mesh = cap.mesh()
	hood.material_override = post.material_override
	hood.position = at
	set_root.add_child(hood)
	var l: OmniLight3D = OmniLight3D.new()
	l.light_color = Color(1.0, 0.76, 0.48)
	l.light_energy = 3.0
	l.omni_range = 6.5
	l.omni_attenuation = 1.3
	l.position = at + Vector3(0.0, 3.1, 0.0)
	l.shadow_enabled = false
	set_root.add_child(l)
	lamps.append(l)


## A low round planter full of grass blades (one mesh; demo_grass.gdshader bends them with the
## wind and whitens their tips with snow).
func _grass_bed(at: Vector3) -> void:
	var b: NimbluxDemoProps.Builder = NimbluxDemoProps.Builder.new()
	var rr: float = GRASS_R
	b.lathe(PackedVector2Array([Vector2(rr + 0.08, 0.0), Vector2(rr + 0.1, 0.03), Vector2(rr + 0.1, 0.13), Vector2(rr + 0.07, 0.16),
		Vector2(rr + 0.03, 0.16), Vector2(rr, 0.12), Vector2(rr - 0.02, 0.1), Vector2(0.0, 0.1)]), 48, Vector3.ZERO, 40.0)
	var planter: MeshInstance3D = MeshInstance3D.new()
	planter.name = "Planter"
	planter.mesh = b.mesh()
	planter.material_override = _prop_mat(Color(0.2, 0.19, 0.18), 0.8, 0.9)
	planter.position = at
	grass_root.add_child(planter)
	_grass_mat = ShaderMaterial.new()
	_grass_mat.shader = GRASS_SHADER
	_grass_mat.set_shader_parameter("base_color", Color(0.16, 0.26, 0.1))
	_grass_mat.set_shader_parameter("tip_color", Color(0.46, 0.55, 0.24))
	var v: PackedVector3Array = PackedVector3Array()
	var n: PackedVector3Array = PackedVector3Array()
	var uv: PackedVector2Array = PackedVector2Array()
	var idx: PackedInt32Array = PackedInt32Array()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	var count: int = 2600
	for i: int in count:
		var r: float = rr * 0.97 * sqrt(rng.randf())
		var a: float = rng.randf() * TAU
		var base: Vector3 = Vector3(cos(a) * r, 0.1, sin(a) * r)
		var yaw: float = rng.randf() * TAU
		var side: Vector3 = Vector3(cos(yaw), 0.0, sin(yaw)) * 0.035
		var h: float = rng.randf_range(0.22, 0.5) * lerpf(1.0, 0.75, r / rr)
		var lean: Vector3 = Vector3(rng.randf_range(-0.06, 0.06), 0.0, rng.randf_range(-0.06, 0.06))
		var nb: Vector3 = Vector3(-sin(yaw), 0.35, cos(yaw)).normalized()
		var k: int = v.size()
		v.append(base - side)
		v.append(base + side)
		v.append(base + side + Vector3(0.0, h, 0.0) + lean)
		v.append(base - side + Vector3(0.0, h, 0.0) + lean)
		for j: int in 4:
			n.append(nb)
		uv.append(Vector2(0.0, 0.0))
		uv.append(Vector2(1.0, 0.0))
		uv.append(Vector2(1.0, 1.0))
		uv.append(Vector2(0.0, 1.0))
		idx.append_array(PackedInt32Array([k, k + 1, k + 2, k, k + 2, k + 3]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var grass: MeshInstance3D = MeshInstance3D.new()
	grass.name = "Grass"
	grass.mesh = mesh
	grass.material_override = _grass_mat
	grass.position = at
	grass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The blades bend up to about 0.3 m in a gale.
	grass.extra_cull_margin = 0.5
	grass_root.add_child(grass)


## Snow drifts: a gently rolling sheet over the floor in front of the cove. snow_cover lifts it
## through the floor, so its crests show first as patches and then join into a blanket.
func _drift_sheet() -> void:
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.seed = 11
	noise.frequency = 0.32
	noise.fractal_octaves = 3
	var x0: float = -8.0
	var x1: float = 8.0
	var z0: float = -2.6
	var z1: float = 8.0
	var step: float = 0.14
	var nx: int = int((x1 - x0) / step) + 1
	var nz: int = int((z1 - z0) / step) + 1
	var hs: PackedFloat32Array = PackedFloat32Array()
	hs.resize(nx * nz)
	for iz: int in nz:
		for ix: int in nx:
			var x: float = x0 + ix * step
			var z: float = z0 + iz * step
			var h: float = 0.055 + 0.045 * noise.get_noise_2d(x, z)
			# Down into the floor towards the sides and the front (the edge never shows).
			var edge: float = minf(minf(x - x0, x1 - x), z1 - z)
			h -= 0.25 * (1.0 - smoothstep(0.0, 1.6, edge))
			hs[iz * nx + ix] = h
	var v: PackedVector3Array = PackedVector3Array()
	var n: PackedVector3Array = PackedVector3Array()
	var uv: PackedVector2Array = PackedVector2Array()
	var uv2: PackedVector2Array = PackedVector2Array()
	for iz: int in nz:
		for ix: int in nx:
			var x: float = x0 + ix * step
			var z: float = z0 + iz * step
			var hl: float = hs[iz * nx + maxi(ix - 1, 0)]
			var hr: float = hs[iz * nx + mini(ix + 1, nx - 1)]
			var hd: float = hs[maxi(iz - 1, 0) * nx + ix]
			var hu: float = hs[mini(iz + 1, nz - 1) * nx + ix]
			v.append(Vector3(x, hs[iz * nx + ix], z))
			n.append(Vector3(hl - hr, 2.0 * step, hd - hu).normalized())
			uv.append(Vector2(x, z))
			uv2.append(Vector2(0.0, 0.0))
	var idx: PackedInt32Array = PackedInt32Array()
	for iz: int in nz - 1:
		for ix: int in nx - 1:
			var a: int = iz * nx + ix
			idx.append_array(PackedInt32Array([a, a + 1, a + nx + 1, a, a + nx + 1, a + nx]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var snow: ShaderMaterial = NimbluxDemoProps.flat_material(SNOW_COLOR, 0.82, 0.0, 0.1)
	snow.set_shader_parameter("mottle_scale", 0.35)
	_drifts = MeshInstance3D.new()
	_drifts.name = "SnowDrifts"
	_drifts.mesh = mesh
	_drifts.material_override = snow
	_drifts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_drifts.position.y = -0.11
	set_root.add_child(_drifts)
