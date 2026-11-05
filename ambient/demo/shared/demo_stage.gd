@tool
class_name AtmoluxDemoStage
extends Node3D
## The room, the sun, the sky and the camera every ATMOLUX demo and every look shot
## stands on. Demo code, not part of the addon.
##
## **Every number here is from `_dev/look/PASS.md` "demo camera, lighting, background",
## written before the pack was built.** The gun pack was shot, judged cheap, rebuilt and
## re-shot because its camera and lighting were decided after the effects; this file is
## what stops that happening again.
##
##   var stage := AtmoluxDemoStage.new()
##   add_child(stage)
##   stage.set_theme(&"ATTIC")
##   var at: Vector3 = stage.window_spots()[0]          # the main window
##   stage.frame_shaft(at, hit)                          # PASS.md camera for that beam
##
## Four stages from PASS.md: ATTIC (dark room, warm sun through the windows: the hero),
## FOREST_DUSK (canopy shafts), FOREST_NIGHT (fireflies, moon pillars) and MEADOW_NOON
## (bright: the test that a shaft and a particle survive daylight; its sun sits at 40
## degrees and warm since step 2b, because a noon shaft was a short pale box against the
## sky). Step 5 added two for the demos only, never measured against: CAVE (a crack in
## the roof, cold light) and UNDERWATER (blue water over sand, light from the surface).

## Per theme: the floor albedo on Forward+ / Mobile and on Compatibility (the latter
## lights the same albedo brighter, see TERRALUX's stage), the sun (energy, elevation,
## azimuth of the direction it travels), the ambient energy and colour, the two sky
## colours and the wall albedo. Calibrated in step 2's look shots against PASS.md's
## background L (ATTIC 0.08, FOREST_DUSK 0.22, MEADOW_NOON 0.55).
const THEMES: Dictionary = {
	# The attic floor and wall are the albedo step 2b's look_shots calibrated against
	# the screen (PASS.md background L 0.08 on every renderer; `LOOK albedo` lines).
	&"ATTIC": {
		"floor": Color(0.695, 0.526, 0.357), "floor_compat": Color(0.848, 0.648, 0.447),
		"wall": Color(0.166, 0.127, 0.088), "wall_compat": Color(0.181, 0.139, 0.097),
		"boards": 1.0,
		"sun": 1.2, "sun_el": 35.0, "sun_az": 20.7, "sun_color": Color(1.0, 0.90, 0.72),
		"ambient": 0.12, "ambient_color": Color(0.55, 0.62, 0.80),
		"sky_top": Color(0.010, 0.012, 0.018), "sky_bottom": Color(0.030, 0.034, 0.044),
		"bg_l": 0.08,
	},
	&"FOREST_DUSK": {
		"floor": Color(0.20, 0.17, 0.10), "floor_compat": Color(0.17, 0.145, 0.085),
		"wall": Color(0.2, 0.17, 0.12), "boards": 0.0,
		"sun": 0.9, "sun_el": 42.0, "sun_az": 20.7, "sun_color": Color(1.0, 0.82, 0.60),
		"ambient": 0.3, "ambient_color": Color(0.55, 0.60, 0.80),
		"sky_top": Color(0.05, 0.06, 0.12), "sky_bottom": Color(0.20, 0.14, 0.13),
		"bg_l": 0.22,
	},
	&"FOREST_NIGHT": {
		"floor": Color(0.10, 0.11, 0.09), "floor_compat": Color(0.085, 0.095, 0.075),
		"wall": Color(0.12, 0.12, 0.1), "boards": 0.0,
		"sun": 0.35, "sun_el": 50.0, "sun_az": 20.7, "sun_color": Color(0.72, 0.80, 1.0),
		"ambient": 0.08, "ambient_color": Color(0.45, 0.55, 0.85),
		"sky_top": Color(0.008, 0.010, 0.020), "sky_bottom": Color(0.030, 0.036, 0.060),
		"bg_l": 0.04,
	},
	&"MEADOW_NOON": {
		"floor": Color(0.42, 0.44, 0.20), "floor_compat": Color(0.33, 0.35, 0.16),
		"wall": Color(0.3, 0.3, 0.2), "boards": 0.0,
		"sun": 1.3, "sun_el": 40.0, "sun_az": 20.7, "sun_color": Color(1.0, 0.88, 0.68),
		"ambient": 0.8, "ambient_color": Color(0.70, 0.80, 1.0),
		"sky_top": Color(0.30, 0.48, 0.85), "sky_bottom": Color(0.70, 0.78, 0.90),
		"bg_l": 0.55,
	},
	# Demo only, added in step 8 and never measured against PASS.md: the forest floor
	# the leaves land on. FOREST_DUSK's floor (albedo 0.20, sun 0.9 at 42 deg) left the
	# carpet of landed leaves - the best part of that slot - unreadable at 640 px, so
	# this one has a low warm sun, a leaf-litter floor twice as bright and a lifted
	# ambient. The air stays dusk-coloured, so the beams of the other forest slots would
	# still look right on it.
	&"FOREST_AUTUMN": {
		"floor": Color(0.44, 0.32, 0.16), "floor_compat": Color(0.36, 0.26, 0.13),
		"wall": Color(0.30, 0.22, 0.13), "boards": 0.0,
		"sun": 1.25, "sun_el": 20.0, "sun_az": 20.7, "sun_color": Color(1.0, 0.80, 0.55),
		"ambient": 0.46, "ambient_color": Color(0.72, 0.78, 0.95),
		"sky_top": Color(0.12, 0.18, 0.30), "sky_bottom": Color(0.42, 0.36, 0.30),
		"bg_l": 0.30,
	},
	# The cave's sun is the light through the crack in its roof: steep (the crack
	# preset's aim, 65 degrees) and cold. The roof keeps the sky out.
	&"CAVE": {
		"floor": Color(0.20, 0.21, 0.22), "floor_compat": Color(0.17, 0.18, 0.19),
		"wall": Color(0.16, 0.17, 0.18), "boards": 0.0,
		"sun": 0.9, "sun_el": 65.0, "sun_az": 6.8, "sun_color": Color(0.80, 0.88, 1.0),
		"ambient": 0.1, "ambient_color": Color(0.40, 0.50, 0.60),
		"sky_top": Color(0.006, 0.008, 0.012), "sky_bottom": Color(0.020, 0.024, 0.032),
		"bg_l": 0.06,
	},
	# Under water: light from the surface, steep and blue-green, a strong ambient (the
	# water scatters), sand on the floor.
	&"UNDERWATER": {
		# Step 8: deeper water. The old tank (sand 0.30, ambient 0.5) was lit evenly
		# from every side, so a SKYLIGHT beam had nothing to stand against at 640 px.
		"floor": Color(0.24, 0.27, 0.25), "floor_compat": Color(0.21, 0.24, 0.22),
		"wall": Color(0.10, 0.15, 0.16), "boards": 0.0,
		"sun": 0.8, "sun_el": 70.0, "sun_az": 10.0, "sun_color": Color(0.60, 0.85, 0.95),
		"ambient": 0.22, "ambient_color": Color(0.20, 0.45, 0.60),
		"sky_top": Color(0.01, 0.07, 0.14), "sky_bottom": Color(0.04, 0.18, 0.27),
		"bg_l": 0.10,
	},
}

## The palette of each theme (loaded at run time, not preloaded: on 4.4.1 a .tres
## preloaded in a class-level const of a demo script came back without its script,
## and every `as AtmoluxShaft3D` in the scene was null after it).
const PALETTE_DIR: String = "res://addons/atmolux_fx/palettes/"
const PALETTE_FOR: Dictionary = {
	&"ATTIC": "warm_sun", &"FOREST_DUSK": "forest", &"FOREST_NIGHT": "cold_moon",
	&"MEADOW_NOON": "warm_sun", &"CAVE": "cave", &"UNDERWATER": "underwater",
	&"FOREST_AUTUMN": "dusk",
}
## The cave's crack: where its roof opens (world).
const CAVE_CRACK: Vector3 = Vector3(-2.9, 4.2, -1.6)
## The water surface of the UNDERWATER stage (world y): the bright card the shafts come
## from and the bubbles pop at.
const WATER_SURFACE_Y: float = 4.6

## Camera: eye height, pitch and lens (PASS.md).
const EYE_HEIGHT: float = 1.6
const CAM_PITCH_DEG: float = 6.0
const CAM_FOV: float = 50.0
## The beam's vertical span as a share of the frame height (PASS.md: 55-65 %). Step 7
## swept it against the camera's side offset on both Forward+ and Compatibility (12
## cells, `look_shots --only=tune`): 0.62 with ATTIC_SIDE 1.2 m is the only cell where
## the beam's area clears H1's 12 % (12.3 / 14.3 %) and both boxes stay inside G2's
## 384 px (beam 351 / 354, changed 366 / 375). 0.60 left the area at 11.3 %.
const BEAM_SHARE: float = 0.62
## How far to the right of the beam's middle the attic camera stands (it yaws back to
## the beam): the window wall is seen more from the front and the horizontal run of the
## beam - the long side of its box - is foreshortened.
const ATTIC_SIDE: float = 1.2
## The three-window camera: degrees around the window wall's normal (0 = straight at the
## wall, 90 = along it, where the near beam lies over the far one) and the distance from
## the middle of the beams. Step 7 counted 3 / 3 / 3 / 2 separate beams at 25 / 40 / 55 /
## 70 deg; 55 is the one that also keeps the changed-pixel box inside G2 (329 px).
const THREE_AZIMUTH: float = 55.0
const THREE_DIST: float = 7.0
## Where the beam's middle sits down the frame (0 = top).
const CAM_CENTER_Y: float = 0.45
const SUN_SHADOW_BLUR: float = 1.0
const GROUND_SIZE: float = 160.0
const SKY_RADIUS: float = 300.0

## The attic: floor y = 0, the window wall at x = WALL_X, the back wall at z = BACK_Z.
const WALL_X: float = -4.6
const BACK_Z: float = -4.5
const RIGHT_X: float = 4.6
const FRONT_Z: float = 7.5
const WALL_H: float = 3.7
const RIDGE_Y: float = 4.5
const WINDOW_W: float = 1.1
const WINDOW_H: float = 1.0
const WINDOW_BOTTOM: float = 2.2
## How far the walls reach under the floor (no sunlit ground shows at the seam).
const WALL_SINK: float = 0.4
## z of the three windows on the attic's left wall; the first is the hero's.
const WINDOW_Z: Array[float] = [-1.0, -3.7, 1.9]

const GROUND_SHADER: Shader = preload("res://demo/shared/demo_ground.gdshader")
const SKY_SHADER: Shader = preload("res://demo/shared/demo_sky.gdshader")

var camera: Camera3D
var sun: DirectionalLight3D
var ground: MeshInstance3D
var sky: MeshInstance3D
var world_env: WorldEnvironment
var props: Node3D

var _sky_mat: ShaderMaterial
var _ground_mat: ShaderMaterial
var _theme: StringName = &"ATTIC"
var _wall_mat: ShaderMaterial
## How many of the attic windows are open (the rest are shuttered): 1 for the hero
## shots, 3 for the three-window scene and the GIF.
var window_count: int = 1


func _ready() -> void:
	if ground == null:
		build()


func build() -> void:
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(GROUND_SIZE, GROUND_SIZE)
	plane.subdivide_width = 16
	plane.subdivide_depth = 16
	ground = MeshInstance3D.new()
	ground.name = "Ground"
	ground.mesh = plane
	_ground_mat = ShaderMaterial.new()
	_ground_mat.shader = GROUND_SHADER
	ground.material_override = _ground_mat
	add_child(ground)

	var dome: SphereMesh = SphereMesh.new()
	dome.radius = SKY_RADIUS
	dome.height = SKY_RADIUS * 2.0
	dome.radial_segments = 24
	dome.rings = 12
	sky = MeshInstance3D.new()
	sky.name = "Sky"
	sky.mesh = dome
	sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sky.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_sky_mat = ShaderMaterial.new()
	_sky_mat.shader = SKY_SHADER
	sky.material_override = _sky_mat
	add_child(sky)

	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.shadow_enabled = true
	sun.shadow_blur = SUN_SHADOW_BLUR
	sun.directional_shadow_max_distance = 60.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	add_child(sun)

	world_env = WorldEnvironment.new()
	world_env.name = "Env"
	add_child(world_env)

	props = Node3D.new()
	props.name = "Props"
	add_child(props)

	camera = Camera3D.new()
	camera.name = "Camera"
	camera.fov = CAM_FOV
	camera.near = 0.05
	camera.far = 400.0
	add_child(camera)
	set_theme(_theme)


func _row(id: StringName) -> Dictionary:
	var row: Dictionary = {}
	row = THEMES.get(id, THEMES[&"ATTIC"])
	return row


func _rf(key: String) -> float:
	var v: float = 0.0
	v = _row(_theme)[key]
	return v


func _rc(key: String) -> Color:
	var c: Color = Color.WHITE
	c = _row(_theme)[key]
	return c


## Switches the stage: ATTIC, FOREST_DUSK, FOREST_NIGHT, MEADOW_NOON, CAVE,
## UNDERWATER or FOREST_AUTUMN.
func set_theme(id: StringName) -> void:
	_theme = id if THEMES.has(id) else &"ATTIC"
	if _ground_mat != null:
		_ground_mat.set_shader_parameter("ground_color", floor_albedo())
		_ground_mat.set_shader_parameter("boards", _rf("boards"))
	if sun != null:
		sun.light_energy = _rf("sun")
		sun.light_color = _rc("sun_color")
		var d: Vector3 = sun_travel()
		sun.look_at_from_position(-d * 20.0, Vector3.ZERO, Vector3.UP)
	# The pack's shafts follow the stage's sun (PASS.md: the key light and the shaft
	# agree, or the shadow and the pool disagree and the picture lies).
	Atmolux.sun_direction = -sun_travel()
	if _sky_mat != null:
		_sky_mat.set_shader_parameter("sky_top", _rc("sky_top"))
		_sky_mat.set_shader_parameter("sky_horizon", _rc("sky_bottom"))
	if world_env != null:
		var env: Environment = Environment.new()
		# A flat colour and a coloured ambient, no Sky resource (it leaks a texture on
		# Compatibility at exit), no glow (it differs per renderer), linear tonemap.
		env.background_mode = Environment.BG_COLOR
		env.background_color = _rc("sky_bottom")
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = _rc("ambient_color")
		env.ambient_light_energy = _rf("ambient")
		env.glow_enabled = false
		env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		world_env.environment = env
	if props != null:
		_build_props()


## The direction the sun's light travels, world space.
func sun_travel() -> Vector3:
	var el: float = deg_to_rad(_rf("sun_el"))
	var az: float = deg_to_rad(_rf("sun_az"))
	return Vector3(cos(el) * cos(az), -sin(el), cos(el) * sin(az)).normalized()


## The floor albedo for this theme on the renderer that is running.
func floor_albedo() -> Color:
	return _rc("floor_compat" if is_compatibility() else "floor")


## Raises this stage's ambient light for one demo slot (step 8: the night forest behind
## the fireflies). set_theme puts the theme's own number back.
func lift_ambient(energy: float) -> void:
	if world_env == null or world_env.environment == null:
		return
	var env: Environment = world_env.environment
	env.ambient_light_energy = maxf(env.ambient_light_energy, energy)


## Raises this stage's sky and background for one demo slot, keeping whichever of the
## two colours is already brighter. set_theme puts the theme's own colours back.
## The Lite demo uses it on FOREST_NIGHT, whose sky sits at PASS.md's background L 0.04:
## on a store page or a first run that is a black rectangle with dots on it, and the
## free pack's one node has nothing to stand in front of (desk QA 10/17).
func lift_sky(top: Color, horizon: Color) -> void:
	if _sky_mat != null:
		var t: Color = _rc("sky_top")
		var b: Color = _rc("sky_bottom")
		var lt: Color = top if top.get_luminance() > t.get_luminance() else t
		var lb: Color = horizon if horizon.get_luminance() > b.get_luminance() else b
		_sky_mat.set_shader_parameter("sky_top", lt)
		_sky_mat.set_shader_parameter("sky_horizon", lb)
		if world_env != null and world_env.environment != null:
			world_env.environment.background_color = lb


## Raises this stage's sun for one demo slot (the moon of the Lite night forest: the
## trees and the ground need a rim to be seen as trees and ground at 640 px).
## set_theme puts the theme's own number back.
func lift_sun(energy: float) -> void:
	if sun != null:
		sun.light_energy = maxf(sun.light_energy, energy)


## Overrides the floor albedo (the look harness calibrates with it).
func set_floor_albedo(c: Color) -> void:
	if _ground_mat != null:
		_ground_mat.set_shader_parameter("ground_color", c)


## The wall albedo for this theme on the renderer that is running.
func wall_albedo() -> Color:
	var row: Dictionary = _row(_theme)
	if is_compatibility() and row.has("wall_compat"):
		return _rc("wall_compat")
	return _rc("wall")


func set_wall_albedo(c: Color) -> void:
	if _wall_mat != null:
		_wall_mat.set_shader_parameter("side_color", c)
		_wall_mat.set_shader_parameter("top_color", c * 1.05)
		_wall_mat.set_shader_parameter("under_color", c * 0.5)


## PASS.md's background brightness behind the beam for this theme.
func target_bg_l() -> float:
	return _rf("bg_l")


func get_theme_id() -> StringName:
	return _theme


static func is_compatibility() -> bool:
	return RenderingServer.get_current_rendering_method() == "gl_compatibility"


## The palette an effect on this stage uses: the attic and the meadow the warm sun, the
## dusk forest the forest's yellow-green, the night the cold moon, the cave and the water
## their own. The demos and the 2D stage build their colours here, so a node on a stage
## is the same colour in the browser demo, in the showcase and in the shots.
static func palette_for(theme: StringName) -> AtmoluxPalette:
	var name: String = "warm_sun"
	name = PALETTE_FOR.get(theme, "warm_sun")
	return load(PALETTE_DIR + name + ".tres") as AtmoluxPalette


## The frame rate a capture runs at: the `--fixed-fps` on the command line (every
## capture script passes one), else the engine's own. The AXLOOP lines the demo scenes
## print for the media tools use it.
static func capture_fps() -> int:
	var args: PackedStringArray = OS.get_cmdline_args()
	for i: int in args.size() - 1:
		if args[i] == "--fixed-fps":
			return maxi(int(args[i + 1]), 1)
	return maxi(roundi(Engine.get_frames_per_second()), 1)


## Frames the camera on a box (a particle node): its vertical span fills `share` of the
## frame height, PASS.md's "the box takes 55-70 % of the frame width".
func frame_box(centre: Vector3, box: Vector3, share: float = 0.45, side: float = 0.0) -> float:
	var half: Vector3 = Vector3(0.0, box.y * 0.5, 0.0)
	return frame_shaft(centre + half, centre - half, side, share)


## The attic's three window centres (world), the first one the hero's. On the other
## stages: the canopy gaps the shafts come through.
func window_spots() -> Array[Vector3]:
	var out: Array[Vector3] = []
	match _theme:
		&"ATTIC":
			for z: float in WINDOW_Z:
				out.append(Vector3(WALL_X + 0.05, WINDOW_BOTTOM + WINDOW_H * 0.5, z))
		&"FOREST_DUSK", &"FOREST_NIGHT", &"FOREST_AUTUMN":
			out.append(Vector3(-2.3, 4.6, -2.4))
			out.append(Vector3(0.6, 4.8, -3.6))
			out.append(Vector3(-4.2, 4.2, 0.2))
		&"CAVE":
			out.append(CAVE_CRACK)
			out.append(Vector3(1.6, 4.3, -3.2))
			out.append(Vector3(-0.4, 4.4, 0.8))
		&"UNDERWATER":
			out.append(Vector3(-1.0, 5.2, -2.0))
			out.append(Vector3(1.4, 5.2, -3.2))
			out.append(Vector3(-2.8, 5.2, 0.4))
		_:
			out.append(Vector3(-1.2, 4.2, -1.8))
			out.append(Vector3(0.6, 4.4, -2.8))
			out.append(Vector3(-2.6, 4.0, -0.4))
	return out


## Puts the camera where a beam from `origin` to `hit` fills BEAM_SHARE of the frame
## height, at EYE_HEIGHT, pitched CAM_PITCH_DEG down, straight in front of the beam's
## middle (which lands near CAM_CENTER_Y). Returns the camera distance.
func frame_shaft(origin: Vector3, hit: Vector3, side: float = 0.0, share: float = BEAM_SHARE) -> float:
	if camera == null:
		return 0.0
	var mid: Vector3 = (origin + hit) * 0.5
	var span: float = maxf(absf(origin.y - hit.y), 1.0)
	var dist: float = span / (share * 2.0 * tan(deg_to_rad(CAM_FOV * 0.5)))
	# The middle sits CAM_CENTER_Y down the frame when the camera is this much higher
	# than it (the ray to the middle is pitched less than the axis by `lift`).
	var lift: float = atan((1.0 - 2.0 * CAM_CENTER_Y) * tan(deg_to_rad(CAM_FOV * 0.5)))
	var ray_pitch: float = deg_to_rad(CAM_PITCH_DEG) - lift
	var y: float = mid.y + dist * tan(ray_pitch)
	# PASS.md says eye height 1.6 m; keep it unless the beam's middle would leave the
	# frame, and say what was used.
	var eye: float = EYE_HEIGHT if absf(y - EYE_HEIGHT) < 0.6 else clampf(y, 1.2, 3.0)
	camera.position = Vector3(mid.x + side, eye, mid.z + dist)
	aim_camera_at(Vector3(mid.x, eye, mid.z))
	return dist


## Yaws the camera so `point` sits at the horizontal centre of the frame, keeping the
## pitch at CAM_PITCH_DEG and the horizon level (`side` of frame_shaft, the three-window
## scene). The point's height is ignored.
func aim_camera_at(point: Vector3) -> void:
	if camera == null:
		return
	var d: Vector3 = point - camera.position
	var yaw: float = atan2(-d.x, -d.z)
	camera.rotation = Vector3(-deg_to_rad(CAM_PITCH_DEG), yaw, 0.0)


## Puts the camera THREE_AZIMUTH around the window wall's normal, THREE_DIST from
## `centre`, at eye height, yawed back to `centre` (the three-window shot, H8).
func place_azimuth(centre: Vector3, deg: float = THREE_AZIMUTH, dist: float = THREE_DIST) -> void:
	if camera == null:
		return
	var a: float = deg_to_rad(deg)
	var pos: Vector3 = centre + Vector3(cos(a), 0.0, sin(a)) * dist
	pos.y = EYE_HEIGHT
	camera.position = pos
	aim_camera_at(centre)


## Puts the camera on a free spot (the sweep through the beam, the cases grid).
func place_camera(pos: Vector3, look: Vector3) -> void:
	if camera == null:
		return
	camera.position = pos
	camera.look_at(look, Vector3.UP)


# ---------------------------------------------------------------- props

func _build_props() -> void:
	for c: Node in props.get_children():
		props.remove_child(c)
		c.queue_free()
	_wall_mat = null
	match _theme:
		&"ATTIC":
			_build_attic()
		&"FOREST_DUSK", &"FOREST_NIGHT", &"FOREST_AUTUMN":
			_build_forest()
		&"CAVE":
			_build_cave()
		&"UNDERWATER":
			_build_underwater()
		_:
			_build_meadow()


## The attic: the window wall on the left with three windows (the day outside is a
## bright card behind each), the back wall, the right wall, a gabled roof with rafters,
## and barrels, crates and a bookshelf at the edges of the frame, never in the beam's
## path (PASS.md: the middle 40 % of the frame keeps only low things).
func _build_attic() -> void:
	var wall_c: Color = wall_albedo()
	_wall_mat = AtmoluxDemoProps.material(wall_c, 1.0, 0.1, 0.0)
	var wood: ShaderMaterial = AtmoluxDemoProps.material(Color(0.36, 0.26, 0.16), 1.15, 0.14, 0.0)
	var dark_wood: ShaderMaterial = AtmoluxDemoProps.material(Color(0.22, 0.15, 0.09), 1.1, 0.12, 0.0)
	var crate_mat: ShaderMaterial = AtmoluxDemoProps.material(Color(0.42, 0.31, 0.18), 1.12, 0.1, 5.0)
	var iron: ShaderMaterial = AtmoluxDemoProps.material(Color(0.12, 0.11, 0.1), 1.0, 0.05, 0.0)
	# The walls start WALL_SINK under the floor: at the seam a wall standing exactly on
	# the floor let a hairline of sunlit ground outside show through (step 2b).
	var holes: Array[Rect2] = []
	for i: int in mini(window_count, WINDOW_Z.size()):
		var z: float = WINDOW_Z[i]
		holes.append(Rect2(z - BACK_Z - WINDOW_W * 0.5, WINDOW_BOTTOM + WALL_SINK, WINDOW_W, WINDOW_H))
	var sunk: float = WALL_H + WALL_SINK
	# Left wall runs from the back corner towards the camera; the room is on its +x side.
	AtmoluxDemoProps.wall(props, Vector3(WALL_X, -WALL_SINK, BACK_Z), Vector3(WALL_X, -WALL_SINK, FRONT_Z), sunk, holes, _wall_mat, 0.5)
	AtmoluxDemoProps.wall(props, Vector3(RIGHT_X, -WALL_SINK, BACK_Z), Vector3(WALL_X, -WALL_SINK, BACK_Z), sunk, [], _wall_mat, 0.5)
	AtmoluxDemoProps.wall(props, Vector3(RIGHT_X, -WALL_SINK, FRONT_Z), Vector3(RIGHT_X, -WALL_SINK, BACK_Z), sunk, [], _wall_mat, 0.5)
	# Skirting boards along the three walls: the shadow map's bias lit a hairline of
	# floor at every wall base, and a board 14 cm tall shades it (step 2b).
	AtmoluxDemoProps.beam(props, Vector3(WALL_X + 0.05, 0.07, BACK_Z), Vector3(WALL_X + 0.05, 0.07, FRONT_Z), 0.14, dark_wood)
	AtmoluxDemoProps.beam(props, Vector3(WALL_X, 0.07, BACK_Z + 0.05), Vector3(RIGHT_X, 0.07, BACK_Z + 0.05), 0.14, dark_wood)
	AtmoluxDemoProps.beam(props, Vector3(RIGHT_X - 0.05, 0.07, BACK_Z), Vector3(RIGHT_X - 0.05, 0.07, FRONT_Z), 0.14, dark_wood)
	# The bright day behind each window.
	var day: Color = Color(1.0, 0.93, 0.78)
	for i: int in WINDOW_Z.size():
		var z: float = WINDOW_Z[i]
		if i < window_count:
			AtmoluxDemoProps.card(props, Vector3(WALL_X - 0.35, WINDOW_BOTTOM + WINDOW_H * 0.5, z),
				Vector3(0, 0, WINDOW_W + 0.6), Vector3(0, WINDOW_H + 0.6, 0), day)
		else:
			# a shutter: four boards over the opening, on the room side
			for k: int in 4:
				var zz0: float = z - WINDOW_W * 0.5 + WINDOW_W * float(k) / 4.0
				var bb: AtmoluxDemoProps.Builder = AtmoluxDemoProps.Builder.new()
				bb.box(Vector3(WALL_X + 0.01, WINDOW_BOTTOM, zz0 + 0.01),
					Vector3(WALL_X + 0.05, WINDOW_BOTTOM + WINDOW_H, zz0 + WINDOW_W / 4.0 - 0.01))
				var mi: MeshInstance3D = MeshInstance3D.new()
				mi.mesh = bb.mesh()
				mi.material_override = dark_wood
				props.add_child(mi)
		# the frame: two uprights and a crossbar, the pack's slats = 2 + crossbar
		for k: int in 2:
			var zz: float = z - WINDOW_W * 0.5 + WINDOW_W * float(k + 1) / 3.0
			AtmoluxDemoProps.beam(props, Vector3(WALL_X + 0.02, WINDOW_BOTTOM, zz),
				Vector3(WALL_X + 0.02, WINDOW_BOTTOM + WINDOW_H, zz), 0.06, dark_wood)
		AtmoluxDemoProps.beam(props, Vector3(WALL_X + 0.02, WINDOW_BOTTOM + WINDOW_H * 0.5, z - WINDOW_W * 0.5),
			Vector3(WALL_X + 0.02, WINDOW_BOTTOM + WINDOW_H * 0.5, z + WINDOW_W * 0.5), 0.06, dark_wood)
		# sill
		AtmoluxDemoProps.beam(props, Vector3(WALL_X - 0.05, WINDOW_BOTTOM - 0.03, z - WINDOW_W * 0.5 - 0.08),
			Vector3(WALL_X - 0.05, WINDOW_BOTTOM - 0.03, z + WINDOW_W * 0.5 + 0.08), 0.12, wood)
	# Roof: two slopes from the wall tops to the ridge, with rafters under them.
	var roof_b: AtmoluxDemoProps.Builder = AtmoluxDemoProps.Builder.new()
	var lt: Vector3 = Vector3(WALL_X, WALL_H, BACK_Z)
	var lf: Vector3 = Vector3(WALL_X, WALL_H, FRONT_Z)
	var rt: Vector3 = Vector3(RIGHT_X, WALL_H, BACK_Z)
	var rfp: Vector3 = Vector3(RIGHT_X, WALL_H, FRONT_Z)
	var mb: Vector3 = Vector3(0, RIDGE_Y, BACK_Z)
	var mf: Vector3 = Vector3(0, RIDGE_Y, FRONT_Z)
	# The slopes are thin panels seen from inside the attic: `inward` (the last argument)
	# turns the face towards the room and keeps the sunlit outside normal for the shading.
	roof_b.quad(lt, lf, mf, mb, 2.0, 0.5, true)
	roof_b.quad(mb, mf, rfp, rt, 2.0, 0.5, true)
	# gable over the back wall
	roof_b.tri(lt, rt, mb, Vector2(0, 0), Vector2(1, 0), Vector2(0.5, 1), 1.0, true)
	var roof: MeshInstance3D = MeshInstance3D.new()
	roof.mesh = roof_b.mesh()
	roof.material_override = dark_wood
	roof.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	props.add_child(roof)
	var zr: float = BACK_Z + 0.6
	while zr < FRONT_Z:
		AtmoluxDemoProps.beam(props, Vector3(WALL_X, WALL_H - 0.08, zr), Vector3(0, RIDGE_Y - 0.08, zr), 0.14, wood)
		AtmoluxDemoProps.beam(props, Vector3(0, RIDGE_Y - 0.08, zr), Vector3(RIGHT_X, WALL_H - 0.08, zr), 0.14, wood)
		zr += 1.4
	AtmoluxDemoProps.beam(props, Vector3(0, RIDGE_Y - 0.2, BACK_Z), Vector3(0, RIDGE_Y - 0.2, FRONT_Z), 0.18, wood)
	# Props at the edges: barrels in the back-left corner, crates back-right of the
	# beam, a bookshelf on the back wall to the right, one crate front-left.
	AtmoluxDemoProps.barrel(props, Vector3(-3.9, 0, -3.7), 0.32, 0.9, wood, iron, 0.4)
	AtmoluxDemoProps.barrel(props, Vector3(-3.15, 0, -3.95), 0.30, 0.86, wood, iron, 2.1)
	AtmoluxDemoProps.barrel(props, Vector3(-3.6, 0.9, -3.85), 0.29, 0.8, wood, iron, 1.2)
	AtmoluxDemoProps.crate(props, Vector3(0.5, 0, -3.7), 0.74, crate_mat, dark_wood, 0.2)
	AtmoluxDemoProps.crate(props, Vector3(0.5, 0.74, -3.7), 0.58, crate_mat, dark_wood, 0.9)
	AtmoluxDemoProps.crate(props, Vector3(1.4, 0, -3.3), 0.62, crate_mat, dark_wood, -0.3)
	var books: Array[Material] = [
		AtmoluxDemoProps.material(Color(0.5, 0.18, 0.12), 1.0, 0.0, 0.0),
		AtmoluxDemoProps.material(Color(0.18, 0.28, 0.42), 1.0, 0.0, 0.0),
		AtmoluxDemoProps.material(Color(0.46, 0.38, 0.22), 1.0, 0.0, 0.0),
		AtmoluxDemoProps.material(Color(0.22, 0.34, 0.2), 1.0, 0.0, 0.0),
	]
	AtmoluxDemoProps.bookshelf(props, Vector3(2.9, 0, BACK_Z + 0.02), 1.6, 2.1, dark_wood, books, 0.0, 5)
	AtmoluxDemoProps.crate(props, Vector3(-4.0, 0, 1.9), 0.66, crate_mat, dark_wood, 0.5)
	AtmoluxDemoProps.barrel(props, Vector3(-4.05, 0, 3.0), 0.3, 0.84, wood, iron, 0.0)


## A forest: trees in a ring outside the beam's path, a few rocks, and leaf clumps
## overhead that make the canopy the shafts come through.
func _build_forest() -> void:
	var trunk: ShaderMaterial = AtmoluxDemoProps.material(Color(0.22, 0.16, 0.11), 1.05, 0.16, 0.0)
	var leaf: ShaderMaterial = AtmoluxDemoProps.material(Color(0.10, 0.17, 0.08), 1.3, 0.2, 0.0)
	var rock: ShaderMaterial = AtmoluxDemoProps.material(Color(0.24, 0.24, 0.22), 1.25, 0.14, 0.0)
	var spots: Array[Vector3] = [
		Vector3(-6.5, 0, -6.0), Vector3(-3.0, 0, -8.5), Vector3(2.5, 0, -8.0), Vector3(6.0, 0, -5.5),
		Vector3(-7.5, 0, -1.0), Vector3(7.0, 0, -0.5), Vector3(-6.0, 0, 3.5), Vector3(6.5, 0, 4.0),
		Vector3(-1.0, 0, -11.0), Vector3(4.5, 0, -11.5), Vector3(-5.5, 0, -11.0),
	]
	for i: int in spots.size():
		AtmoluxDemoProps.tree(props, spots[i], 7.5 + float(i % 3) * 1.2, 11 + i * 17, trunk, leaf)
	# The canopy the shafts come out of: two big trees just behind the window spots, their
	# crowns over the spots and their trunks beside the beams (step 2b: leaf clumps that
	# hung in the air with nothing under them read as floating props).
	AtmoluxDemoProps.tree(props, Vector3(-3.8, 0, -4.8), 11.0, 301, trunk, leaf)
	AtmoluxDemoProps.tree(props, Vector3(1.9, 0, -6.2), 9.5, 302, trunk, leaf)
	# Leaf clumps between the two crowns, over the beams' openings, closing the canopy.
	for i: int in 4:
		var a: float = 0.7 + float(i) * 1.5
		var p: Vector3 = Vector3(cos(a) * 1.6 - 1.2, 6.6 + float(i % 2) * 0.7, sin(a) * 1.4 - 3.6)
		AtmoluxDemoProps.rock(props, p, Vector3(3.4, 2.2, 3.2), a, 300 + i, leaf, true)
	AtmoluxDemoProps.rock_cluster(props, Vector3(-4.6, 0, 1.2), 0.5, 4, 21, rock)
	AtmoluxDemoProps.rock_cluster(props, Vector3(4.2, 0, 0.6), 0.42, 3, 33, rock)


## A meadow at noon: bright grass, one big tree whose crown the shaft comes through,
## a few trees further back, rocks at the sides.
func _build_meadow() -> void:
	var trunk: ShaderMaterial = AtmoluxDemoProps.material(Color(0.3, 0.22, 0.14), 1.05, 0.16, 0.0)
	var leaf: ShaderMaterial = AtmoluxDemoProps.material(Color(0.22, 0.36, 0.12), 1.3, 0.2, 0.0)
	var rock: ShaderMaterial = AtmoluxDemoProps.material(Color(0.44, 0.42, 0.38), 1.2, 0.14, 0.0)
	# One big tree just behind the shaft's opening: its crown is what the light comes
	# through, its trunk stands beside the beam (step 2b: no leaf clumps in the air).
	AtmoluxDemoProps.tree(props, Vector3(-2.6, 0, -3.6), 9.5, 41, trunk, leaf)
	AtmoluxDemoProps.tree(props, Vector3(5.5, 0, -7.0), 6.0, 42, trunk, leaf)
	AtmoluxDemoProps.tree(props, Vector3(-7.0, 0, -9.0), 7.5, 43, trunk, leaf)
	AtmoluxDemoProps.tree(props, Vector3(2.0, 0, -12.0), 6.5, 44, trunk, leaf)
	for i: int in 2:
		var a: float = 0.4 + float(i) * 2.2
		AtmoluxDemoProps.rock(props, Vector3(cos(a) * 1.5 - 1.6, 5.4 + float(i) * 0.5, sin(a) * 1.4 - 2.6),
			Vector3(3.2, 2.0, 3.0), a, 400 + i, leaf, true)
	AtmoluxDemoProps.rock_cluster(props, Vector3(-4.0, 0, 1.0), 0.45, 4, 51, rock)
	AtmoluxDemoProps.rock_cluster(props, Vector3(3.8, 0, 0.8), 0.4, 3, 52, rock)


## A cave: a ring of big rocks for walls, a rock roof with a crack over CAVE_CRACK the
## light comes through, stalagmites at the edges of the frame and rubble on the floor.
func _build_cave() -> void:
	var rock: ShaderMaterial = AtmoluxDemoProps.material(Color(0.19, 0.20, 0.21), 1.2, 0.16, 0.0)
	var dark_rock: ShaderMaterial = AtmoluxDemoProps.material(Color(0.13, 0.14, 0.15), 1.15, 0.14, 0.0)
	# The walls: boulders around the room, leaning in.
	var ring: Array[Vector3] = [
		Vector3(-6.5, 0, -5.5), Vector3(-3.0, 0, -7.5), Vector3(1.5, 0, -7.5), Vector3(5.0, 0, -6.5),
		Vector3(7.0, 0, -2.5), Vector3(7.0, 0, 2.0), Vector3(-7.5, 0, -1.0), Vector3(-7.0, 0, 3.0),
		Vector3(5.5, 0, 5.5), Vector3(-5.0, 0, 6.5),
	]
	for i: int in ring.size():
		var at: Vector3 = ring[i]
		var h: float = 4.2 + float(i % 3) * 0.7
		AtmoluxDemoProps.rock(props, at, Vector3(3.6 + float(i % 2) * 0.8, h, 3.2), float(i) * 0.7, 500 + i, dark_rock)
	# The roof: rock slabs with the crack open over CAVE_CRACK (CRACK's opening is
	# 1.2 x 0.5 m, the hole a little bigger so the glare is not cut).
	var y: float = 4.7
	var cx: float = CAVE_CRACK.x
	var cz: float = CAVE_CRACK.z
	var hw: float = 0.7
	var hd: float = 0.3
	var b: AtmoluxDemoProps.Builder = AtmoluxDemoProps.Builder.new()
	var x0: float = -9.0
	var x1: float = 9.0
	var z0: float = -9.0
	var z1: float = 9.0
	# four slabs around the hole, their visible face the underside (normal down)
	_roof_quad(b, x0, z0, x1, cz - hd, y)
	_roof_quad(b, x0, cz + hd, x1, z1, y)
	_roof_quad(b, x0, cz - hd, cx - hw, cz + hd, y)
	_roof_quad(b, cx + hw, cz - hd, x1, cz + hd, y)
	var roof: MeshInstance3D = MeshInstance3D.new()
	roof.mesh = b.mesh()
	roof.material_override = dark_rock
	roof.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	props.add_child(roof)
	# the bright day outside the crack (no shadow: it sits over the hole the sun comes through)
	var day: MeshInstance3D = AtmoluxDemoProps.card(props, Vector3(cx, y + 0.5, cz), Vector3(hw * 2.4, 0, 0), Vector3(0, 0, hd * 2.4), Color(0.62, 0.74, 0.90))
	day.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# stalagmites at the sides, rubble on the floor
	var spikes: Array[Vector3] = [Vector3(-4.6, 0, 1.4), Vector3(4.3, 0, 0.2), Vector3(3.6, 0, 2.8), Vector3(-4.0, 0, -3.2)]
	for i: int in spikes.size():
		var h: float = 1.0 + float(i % 2) * 0.6
		AtmoluxDemoProps.rock(props, spikes[i], Vector3(0.55, h, 0.55), float(i), 520 + i, rock)
	AtmoluxDemoProps.rock_cluster(props, Vector3(-3.2, 0, 2.6), 0.5, 4, 531, rock)
	AtmoluxDemoProps.rock_cluster(props, Vector3(3.0, 0, -2.4), 0.45, 3, 532, rock)
	AtmoluxDemoProps.rock_cluster(props, Vector3(1.8, 0, 3.4), 0.35, 3, 533, rock)


## A horizontal slab of roof seen from below (the normal points down).
func _roof_quad(b: AtmoluxDemoProps.Builder, x0: float, z0: float, x1: float, z1: float, y: float) -> void:
	if x1 - x0 < 0.01 or z1 - z0 < 0.01:
		return
	# The slab's normal points down, so the face you see from inside the cave is the rock
	# underside: a cave has a ceiling, not a navy sky. (1.0.0 drew it `inward` - the same
	# inside-out winding as the props - and the cave's top was open; decision #66, the user
	# chose the rock ceiling on 2026-10-17.)
	b.quad(Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1), 2.0, 0.4)


## Under water: sand with rock clusters, kelp (tall tapering stalks, leaning), a sunken
## crate and a barrel at the edges of the frame.
func _build_underwater() -> void:
	var rock: ShaderMaterial = AtmoluxDemoProps.material(Color(0.16, 0.22, 0.22), 1.2, 0.16, 0.0)
	var kelp: ShaderMaterial = AtmoluxDemoProps.material(Color(0.10, 0.30, 0.20), 1.25, 0.2, 0.0)
	var wood: ShaderMaterial = AtmoluxDemoProps.material(Color(0.16, 0.18, 0.15), 1.1, 0.14, 0.0)
	var crate_mat: ShaderMaterial = AtmoluxDemoProps.material(Color(0.18, 0.21, 0.17), 1.1, 0.1, 5.0)
	var iron: ShaderMaterial = AtmoluxDemoProps.material(Color(0.10, 0.12, 0.12), 1.0, 0.05, 0.0)
	var stalks: Array[Vector3] = [
		Vector3(-4.8, 0, -3.5), Vector3(-5.4, 0, -1.0), Vector3(-4.2, 0, 1.2), Vector3(4.6, 0, -4.0),
		Vector3(5.2, 0, -1.4), Vector3(4.4, 0, 1.8), Vector3(-2.6, 0, -6.5), Vector3(2.2, 0, -7.0),
		Vector3(0.4, 0, -8.0), Vector3(-6.5, 0, -6.0), Vector3(6.5, 0, -6.5),
	]
	for i: int in stalks.size():
		var at: Vector3 = stalks[i]
		var h: float = 2.6 + float(i % 3) * 0.9
		var lean: Vector3 = Vector3(cos(float(i) * 1.7) * 0.5, h, sin(float(i) * 1.7) * 0.5)
		AtmoluxDemoProps.beam(props, at, at + lean, 0.16, kelp)
		AtmoluxDemoProps.beam(props, at + lean * 0.55, at + lean * 0.55 + Vector3(cos(float(i) * 2.3) * 0.7, h * 0.35, sin(float(i) * 2.3) * 0.7), 0.1, kelp)
	AtmoluxDemoProps.rock_cluster(props, Vector3(-3.8, 0, 0.6), 0.6, 5, 601, rock)
	AtmoluxDemoProps.rock_cluster(props, Vector3(3.6, 0, 0.2), 0.5, 4, 602, rock)
	AtmoluxDemoProps.rock_cluster(props, Vector3(0.8, 0, -5.0), 0.7, 4, 603, rock)
	AtmoluxDemoProps.rock_cluster(props, Vector3(-1.6, 0, 3.2), 0.35, 3, 604, rock)
	AtmoluxDemoProps.crate(props, Vector3(3.2, 0, 2.6), 0.7, crate_mat, wood, 0.4)
	AtmoluxDemoProps.barrel(props, Vector3(-3.4, 0, 2.9), 0.3, 0.84, wood, iron, 0.9)
	# The surface seen from below: one bright card over everything (no shadow: the sun
	# comes through it).
	var surface: MeshInstance3D = AtmoluxDemoProps.card(props, Vector3(0.0, WATER_SURFACE_Y, 0.0),
		Vector3(80.0, 0.0, 0.0), Vector3(0.0, 0.0, 80.0), Color(0.28, 0.52, 0.62))
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
