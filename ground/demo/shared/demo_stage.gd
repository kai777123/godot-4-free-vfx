@tool
class_name TerraluxDemoStage
extends Node3D
## The floor, the sun, the sky and the camera every TERRALUX demo and every look shot
## stands on. Demo code, not part of the addon.
##
## **Every number here is from `_dev/look/PASS.md` "demo camera, lighting, background",
## which was written before the pack was built and is not moved afterwards.** The previous
## pack was shot, judged "cheap", rebuilt and re-shot because its camera and its lighting
## were decided after the effects; this file is what stops that happening again.
##
##   var stage := TerraluxDemoStage.new()
##   add_child(stage)
##   stage.set_theme(&"DIRT_FIELD")
##   stage.frame_effect(3.2)              # puts the camera where a 3.2 m effect fills 40 %
##
## The three themes are the two ends of the brightness range plus the middle, because an
## effect that only reads on one of them disappears on the other: SAND_FLATS is where a
## pale dust cloud is lost and STONE_HALL is where a dark groove is lost.
##
## A theme is defined by **what reaches the screen**, not by the albedo in the material:
## the Compatibility renderer (which is also what the Web export uses) lights the same
## albedo up to 45 % brighter than Forward+ does (`_dev/probe/NOTES.md` C1), so the albedo
## is picked per renderer from a table that was calibrated by measuring the floor in the
## look shots. Without that, the browser demo and the store GIFs are different pictures and
## PASS.md G5 (no blown-out white) cannot be measured at all.

## Target screen brightness L of the bare floor, per theme. The measured value of the
## shipped albedo table is within 0.01 of these on all three renderers.
##
## DIRT_FIELD came down from 0.18 to 0.13 in the second look round (step 05): next to the
## competitors' sheets the hero was a mid-brown effect on a mid-brown floor under a
## mid-brown sky, and nothing in it survived being shrunk to a thumbnail. Everything the
## pack throws up is a warm mid grey, so the floor it comes off has to be darker than it
## is. 0.13 and not lower, because the "18 % of the effect darker than the floor" half of
## PASS.md G6 is only physically paintable above a floor L of 0.12.
const THEME_SCREEN_L: Dictionary = {
	&"STONE_YARD": 0.23,
	&"DIRT_FIELD": 0.13,
	&"SAND_FLATS": 0.62,
	&"STONE_HALL": 0.09,
}

## theme -> hue (the colour of the floor at full brightness), the floor albedo on
## Forward+ / Mobile and on Compatibility, the sun and ambient energy, and the two sky
## colours.
##
## **The two albedos are measured, not chosen.** `_dev/look_shots.gd` renders the floor,
## reads its brightness back out of the frame and corrects the albedo until the floor
## lands on THEME_SCREEN_L on the renderer that is running; these are the numbers it
## settled on, and they are inside 0.01 of the target on all three renderers
## (`_dev/look/measured_4.7.2.json`). Forward+ and Mobile agree to within 0.005, so they
## share a column.
## `dust_hue` is the colour the cloud and the loose debris are built from, and it is a
## separate field from `hue` because of what the second look round left behind: a stage
## where the floor, the dust, the rock and the sky were all one warm grey, so the only
## thing separating the effect from its background was brightness. On STONE_YARD the floor
## is cool grey stone and everything the slam throws up is warm soil from under it, which
## is the hue separation the shelf comparison asked for (decision #10 B) and is also how a
## paved yard actually breaks.
const THEMES: Dictionary = {
	## The hero stage from round 3 on: cool grey stone, warm low sun, warm dust.
	## Brighter than DIRT_FIELD on purpose, and that is not a step back from round 2's
	## "the floor has to be darker than what comes off it". Round 2 darkened the floor
	## because the effect and the floor were the same warm grey and brightness was the
	## only thing left to tell them apart. Here hue does that, which buys the floor back
	## the room a groove needs: a crack can only be 0.1 darker than the floor before it is
	## black, and at 0.13 there was nothing of it left at 640 px.
	&"STONE_YARD": {
		"hue": Color(0.80, 0.86, 1.0), "dust_hue": Color(1.0, 0.84, 0.62),
		"albedo": Color(0.233, 0.250, 0.291), "albedo_compat": Color(0.195, 0.210, 0.244),
		"sun": 1.2, "ambient": 0.5,
		"sky_top": Color(0.016, 0.020, 0.030), "sky_bottom": Color(0.058, 0.064, 0.082),
	},
	&"DIRT_FIELD": {
		"hue": Color(1.0, 0.88, 0.76),
		"albedo": Color(0.241, 0.195, 0.149), "albedo_compat": Color(0.197, 0.161, 0.125),
		"sun": 1.15, "ambient": 0.55,
		"sky_top": Color(0.020, 0.024, 0.034), "sky_bottom": Color(0.075, 0.079, 0.092),
	},
	&"SAND_FLATS": {
		"hue": Color(1.0, 0.92, 0.72),
		"albedo": Color(0.551, 0.508, 0.398), "albedo_compat": Color(0.379, 0.348, 0.272),
		"sun": 1.3, "ambient": 0.85,
		"sky_top": Color(0.17, 0.23, 0.34), "sky_bottom": Color(0.40, 0.44, 0.50),
	},
	&"STONE_HALL": {
		"hue": Color(0.94, 0.95, 1.0),
		"albedo": Color(0.201, 0.203, 0.212), "albedo_compat": Color(0.215, 0.216, 0.226),
		"sun": 0.45, "ambient": 0.45,
		"sky_top": Color(0.012, 0.014, 0.018), "sky_bottom": Color(0.042, 0.045, 0.052),
	},
}

## Camera: a 3/4 overhead view. 19 degrees above the floor. It stood at 24 for the first
## look round; the second round took it down, because at 24 degrees a rock shard is seen
## from above, where a wedge is a triangle of ground-coloured pixels and not a thing
## standing up. Not below about 16, where the dust hides the crack it came out of.
## Round 3 took it from 19 to 12: at 19 the camera stands 3.3 m off the floor, which is
## a drone looking down at a small event, and the scale props read as toys. 12 degrees at
## the distance below puts the eye 1.6 m up - a person standing in front of the slam.
## Not lower: the floor measurements in `tools/look_ground.py` stretch the picture back up
## by 1/sin(elevation) to measure the crack on the ground, and below about 10 degrees that
## affine un-squash stops matching what perspective actually did to the disc.
const CAM_ELEVATION_DEG: float = 12.0
## 48 to 56 in round 3. A wider lens is what makes a lower eye possible at all: framing
## fixes `distance x tan(fov/2)`, so a wider lens brings the camera in, and a camera that
## is closer can be lower without the elevation angle going to nothing. It also puts the
## near rim of the crack much closer to the eye than the far one, which is most of why the
## effect stops looking small.
const CAM_FOV: float = 56.0
## Where the middle of the effect sits, as a fraction of the screen height from the top.
## Slightly below the middle, which leaves the room above that a soil column needs.
const CAM_CENTER_Y: float = 0.62
## Camera distance as a multiple of the effect radius. Measured, not guessed: it was 3.5
## for the first look round, which put the widest frame of a slam at 231 px of 640 - 36 %
## of the frame, inside the old PASS.md G2 (30-50 %) and still a small brown event in the
## middle of a big brown picture next to the competitors sheets. 2.5 was too far the
## other way - 67 % of the width, with the cloud running out of the frame. 3.15 put it
## at 0.594 of a ceiling of 0.60, which leaves no room for a ground that throws more
## dust than dirt does, and 3.4 fell just under the floor of 0.45. 3.3 measures
## 0.448 - a hair under N1's floor of 0.45 - and 3.2 measures 0.46-0.47.
## 3.2 at fov 48 measured 0.46-0.47 of the frame. Round 3 wants 0.50-0.60 (the brief for
## the store sheet) at fov 56: the frame is 2 x d x tan(28) x 16/9 wide, so 7.5 m of
## effect reaches 0.52 of it at 2.4 radii. The remaining room up to G2's 400 px ceiling is
## what a ground that throws more dust than dirt does needs.
const CAM_DIST_PER_RADIUS: float = 2.4
## Key light: 38 degrees up and 110 degrees round from the camera - side-on, a little
## behind the effect, so a standing slab has a sunlit face and a dark face and its contact
## shadow still falls towards the camera. It stood at 130 for the first look round, which
## is backlight: at the second round's lower camera every face a buyer sees of a rock was
## a face the sun never reached, and no amount of albedo made the shards read. Warm, because
## the ambient and the rim are cool and a dust cloud only has a lit side and a shadow side
## if the two ends of the light are different colours.
const SUN_ELEVATION_DEG: float = 38.0
const SUN_AZIMUTH_DEG: float = 110.0
const SUN_SHADOW_BLUR: float = 1.0
const SUN_COLOR: Color = Color(1.0, 0.91, 0.78)
## Rim light: low, from behind the effect and the other side, cool and weak, no shadow.
## PASS.md said "no rim light" after the gun pack, where a light from above and behind
## halved the contrast of a dark groove. This one is at 14 degrees and 0.3 energy, and
## whatever of it lands on the floor is taken straight back out by the albedo calibration,
## so what is left is an edge on the things that stand up: dust, shards, thrown clods.
const RIM_ELEVATION_DEG: float = 14.0
const RIM_AZIMUTH_DEG: float = -46.0
const RIM_ENERGY: float = 0.38
const RIM_COLOR: Color = Color(0.72, 0.82, 1.0)
## Size of the floor plane in metres, and of the sky dome.
const GROUND_SIZE: float = 160.0
const SKY_RADIUS: float = 300.0

const GROUND_SHADER: Shader = preload("res://demo/shared/demo_ground.gdshader")
const SKY_SHADER: Shader = preload("res://demo/shared/demo_sky.gdshader")

var camera: Camera3D
var sun: DirectionalLight3D
var rim: DirectionalLight3D
var ground: MeshInstance3D
var sky: MeshInstance3D
var world_env: WorldEnvironment
var props: Node3D

var _sky_mat: ShaderMaterial
var _rock_mat: ShaderMaterial

var _theme: StringName = &"DIRT_FIELD"
var _ground_mat: ShaderMaterial
var _radius: float = 3.2


func _ready() -> void:
	if ground == null:
		build()


## Creates the floor, the sun, the sky and the camera. Called by _ready(), or by hand
## before the node enters the tree.
func build() -> void:
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(GROUND_SIZE, GROUND_SIZE)
	plane.subdivide_width = 24
	plane.subdivide_depth = 24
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
	sun.light_color = SUN_COLOR
	sun.shadow_enabled = true
	sun.shadow_blur = SUN_SHADOW_BLUR
	sun.directional_shadow_max_distance = 60.0
	add_child(sun)

	# No shadow on the rim: a second shadow map costs a pass, and two contact shadows
	# under one rock is what makes a lit shard read as two flat cards (PASS.md S4).
	rim = DirectionalLight3D.new()
	rim.name = "Rim"
	rim.light_color = RIM_COLOR
	rim.light_energy = RIM_ENERGY
	rim.shadow_enabled = false
	add_child(rim)

	world_env = WorldEnvironment.new()
	world_env.name = "Env"
	add_child(world_env)

	props = Node3D.new()
	props.name = "Props"
	add_child(props)
	_build_props()

	camera = Camera3D.new()
	camera.name = "Camera"
	camera.fov = CAM_FOV
	camera.near = 0.05
	camera.far = 400.0
	add_child(camera)

	set_theme(_theme)
	frame_effect(_radius)


## Scale references at the left and right edges. PASS.md keeps the middle 40 % of the
## frame clear: a prop standing in the dust is the one thing that makes a buyer misread
## the size of the effect.
##
## Code-built rocks in clusters of three to five (TerraluxDemoRocks), not boxes: the
## review of 2026-10-12 (item 10) found that a crate next to a rock effect says "toy
## scene", and a pile of stones made the same way the pack's own shards are made says
## "yard". Round 3 halved the props and pushed them out; the sizes stay at 0.34-0.56 m
## for the big stone of each pile, at the edge of the frame, never in front of the effect.
func _build_props() -> void:
	for c: Node in props.get_children():
		props.remove_child(c)
		c.queue_free()
	_rock_mat = TerraluxDemoRocks.material(palette_for(_theme))
	_rock_mat.set_shader_parameter("sun_dir", key_direction())
	var bigs: Array[float] = [0.50, 0.40, 0.56]
	var counts: Array[int] = [4, 3, 5]
	var spots: Array[Vector3] = [
		Vector3(-5.2, 0.0, 1.4), Vector3(-5.9, 0.0, -1.7), Vector3(5.5, 0.0, -0.3),
	]
	for i: int in spots.size():
		TerraluxDemoRocks.cluster(props, spots[i], bigs[i], counts[i], 7 + i * 13, _rock_mat)


## Switches ground theme. The ids are the keys of THEMES: DIRT_FIELD, SAND_FLATS,
## STONE_HALL.
func set_theme(id: StringName) -> void:
	var row: Dictionary = {}
	row = THEMES.get(id, THEMES[&"DIRT_FIELD"])
	_theme = id if THEMES.has(id) else &"DIRT_FIELD"
	if _ground_mat != null:
		_ground_mat.set_shader_parameter("ground_color", ground_albedo())
	if _rock_mat != null:
		TerraluxDemoRocks.recolour(_rock_mat, palette_for(_theme))
	var sun_energy: float = 1.0
	sun_energy = row["sun"]
	var ambient: float = 0.9
	ambient = row["ambient"]
	if sun != null:
		# The sun stands at this azimuth and elevation and points at the middle.
		sun.light_energy = sun_energy
		sun.position = light_spot(SUN_ELEVATION_DEG, SUN_AZIMUTH_DEG)
		sun.look_at(Vector3.ZERO, Vector3.UP)
	if rim != null:
		rim.position = light_spot(RIM_ELEVATION_DEG, RIM_AZIMUTH_DEG)
		rim.look_at(Vector3.ZERO, Vector3.UP)
	if _sky_mat != null:
		_sky_mat.set_shader_parameter("sky_top", row["sky_top"])
		_sky_mat.set_shader_parameter("sky_horizon", row["sky_bottom"])
	if world_env != null:
		var env: Environment = Environment.new()
		var top: Color = Color.BLACK
		top = row["sky_top"]
		var bottom: Color = Color.BLACK
		bottom = row["sky_bottom"]
		# A flat band of sky and a coloured ambient, and **no Sky resource**: on the
		# Compatibility renderer a Sky leaks its two textures when the window closes
		# ("Texture with GL ID of 25: leaked 349524 bytes"), and PASS.md C1 counts every
		# error line in a capture log. Nothing is lost: at the 24 degree camera the sky is
		# the top tenth of the frame, and PASS.md keeps hills and clouds out of it anyway
		# because they mix with the dust.
		env.background_mode = Environment.BG_COLOR
		env.background_color = bottom
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		# The sky is dark now, so the ambient takes its colour but not its brightness:
		# the shadow side of everything is cool, which is the other half of "warm key,
		# cool rim". The level is the theme's own, and the floor albedo is calibrated
		# against the screen afterwards either way.
		var sky_mix: Color = top.lerp(bottom, 0.5)
		var sky_l: float = maxf(0.2126 * sky_mix.r + 0.7152 * sky_mix.g
			+ 0.0722 * sky_mix.b, 0.001)
		env.ambient_light_color = sky_mix * (0.30 / sky_l)
		env.ambient_light_energy = ambient * 1.6
		# No glow and no rim light: PASS.md says a glow halves the contrast of a dark
		# groove, which is the one thing a ground VFX has.
		env.glow_enabled = false
		env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		world_env.environment = env


## The floor albedo this theme uses on the renderer that is running.
func ground_albedo() -> Color:
	var row: Dictionary = {}
	row = THEMES.get(_theme, THEMES[&"DIRT_FIELD"])
	var key: String = "albedo_compat" if is_compatibility() else "albedo"
	var c: Color = Color.WHITE
	c = row[key]
	return c


## Overrides the floor albedo (the look harness uses it while it calibrates the themes).
func set_ground_albedo(c: Color) -> void:
	if _ground_mat != null:
		_ground_mat.set_shader_parameter("ground_color", c)


## The colours a theme's floor asks for (ground, shadow, lip, dust, debris, mark): the
## ground colour at the theme's own brightness, with the groove and the lip pulled apart
## in value from it. The full pack's demo builds its palettes from the same numbers; the
## Lite demo only colours the rocks with them.
static func palette_for(theme: StringName) -> Dictionary:
	var row: Dictionary = {}
	row = THEMES.get(theme, THEMES[&"DIRT_FIELD"])
	var hue: Color = Color.WHITE
	hue = row["hue"]
	var want: float = 0.18
	want = THEME_SCREEN_L.get(theme, 0.18)
	var l_hue: float = 0.2126 * hue.r + 0.7152 * hue.g + 0.0722 * hue.b
	var ground: Color = hue * (want / maxf(l_hue, 0.001))
	# What the cloud and the loose rock are made of. Normally the floor's own colour; a
	# theme can name a different one (STONE_YARD: a cool stone floor with warm soil under
	# it), which is the only thing in the stage that separates the effect from its
	# background by hue instead of by brightness.
	var dust_hue: Color = hue
	if row.has("dust_hue"):
		dust_hue = row["dust_hue"]
	var l_dust: float = 0.2126 * dust_hue.r + 0.7152 * dust_hue.g + 0.0722 * dust_hue.b
	var warm: Color = dust_hue * (want / maxf(l_dust, 0.001))
	var pal: Dictionary = {}
	pal["ground"] = ground
	# The groove and the lip are built from the floor's own colour, pulled apart in value.
	# The palette itself enforces the minimum drop and rise (terralux_palette.gd).
	pal["shadow"] = Color.from_hsv(ground.h, ground.s * 0.95, ground.v * 0.22)
	pal["lip"] = Color.from_hsv(ground.h, ground.s * 0.72,
		minf(ground.v * 1.9, ground.v + 0.22))
	# The cloud belongs to the floor it came off: a dark hall does not throw up a white
	# one. The ground row's own dust colour is mixed in by the shader.
	pal["dust"] = Color(minf(warm.r * 2.1, 1.0), minf(warm.g * 2.1, 1.0),
		minf(warm.b * 2.1, 1.0), 0.52)
	pal["debris"] = warm * 1.3
	pal["mark"] = Color(ground.r * 0.4, ground.g * 0.4, ground.b * 0.4, 0.75)
	return pal


## Where a light of this elevation and azimuth stands.
static func light_spot(elevation_deg: float, azimuth_deg: float) -> Vector3:
	var el: float = deg_to_rad(elevation_deg)
	var az: float = deg_to_rad(azimuth_deg)
	return Vector3(sin(az) * cos(el), sin(el), cos(az) * cos(el)) * 20.0


## The demos' footsteps, turned up (QA of 2026-10-14: "the dust can be overdone"). The
## presets keep the quiet values a game wants under every step; a demo seen at 640 px
## needs the steps and the landing to read at a glance. Everything here is an exported
## property of TerraluxFootfall3D, so the Lite pack can do exactly the same.
static func boost_footfall(foot: TerraluxFootfall3D) -> void:
	foot.life = 1.5
	foot.dust_amount = 1.8
	foot.opacity = 0.72
	foot.step_puffs = 12
	foot.step_radius = 0.5
	foot.step_rise = 0.32
	foot.land_puffs = 28
	foot.land_radius = 2.1
	foot.land_rise = 0.7
	foot.grit_count = 10


## The direction the key light comes **from**. The dust shader lights its puffs with it
## (`Terralux.sun_direction`), and a project whose sun is somewhere else sets that once.
static func key_direction() -> Vector3:
	return light_spot(SUN_ELEVATION_DEG, SUN_AZIMUTH_DEG).normalized()


## The frame rate a capture runs at: the `--fixed-fps` on the command line (every
## capture script passes one), else the engine's own. The TXLOOP lines the demo scenes
## print for tools/make_media.py use it; the process delta of the first frames of a
## `--write-movie` run is not the fixed step, so it cannot be read from there.
static func capture_fps() -> int:
	var args: PackedStringArray = OS.get_cmdline_args()
	for i: int in args.size() - 1:
		if args[i] == "--fixed-fps":
			return maxi(int(args[i + 1]), 1)
	return maxi(roundi(Engine.get_frames_per_second()), 1)


static func is_compatibility() -> bool:
	return RenderingServer.get_current_rendering_method() == "gl_compatibility"


func get_theme_id() -> StringName:
	return _theme


## Target screen brightness of the bare floor for the current theme.
func target_screen_l() -> float:
	var v: float = 0.18
	v = THEME_SCREEN_L.get(_theme, 0.18)
	return v


## Puts the camera where an effect of `radius` metres fills PASS.md G2's share of the
## frame, at the fixed elevation and fov, with the middle of the effect at CAM_CENTER_Y.
## `elevation_deg` below 0 uses the stage's own CAM_ELEVATION_DEG, which is what every
## demo scene wants. It is an argument at all for the look captures: a mark that lies flat
## on the floor is two pixels tall at 12 degrees, so the shots that measure one raise the
## camera (`_dev/look_nodes.gd` ELEV_FOR). Nothing that ships passes it.
func frame_effect(radius: float, center: Vector3 = Vector3.ZERO,
		elevation_deg: float = -1.0) -> void:
	_radius = maxf(radius, 0.1)
	if camera == null:
		return
	var dist: float = _radius * CAM_DIST_PER_RADIUS
	var el: float = deg_to_rad(elevation_deg if elevation_deg >= 0.0
		else CAM_ELEVATION_DEG)
	var pos: Vector3 = center + Vector3(0.0, sin(el), cos(el)) * dist
	camera.position = pos
	# Aiming straight at the middle would put it in the centre of the frame. It has to sit
	# at CAM_CENTER_Y, so the aim is lifted by the angle that one sixth of a frame is.
	var to_center: Vector3 = (center - pos).normalized()
	var off_ndc: float = 1.0 - 2.0 * CAM_CENTER_Y
	var lift: float = atan(absf(off_ndc) * tan(deg_to_rad(CAM_FOV * 0.5)))
	var right: Vector3 = to_center.cross(Vector3.UP).normalized()
	if right.length_squared() < 0.5:
		right = Vector3.RIGHT
	# `right` is to_center x UP, and a positive turn around it always lifts the aim, so a
	# middle below the centre of the frame (off_ndc < 0) means aiming higher.
	var aim: Vector3 = to_center.rotated(right, lift if off_ndc < 0.0 else -lift)
	camera.look_at(pos + aim, Vector3.UP)


## Where the camera is, as a multiple of the radius it was framed for.
func get_camera_distance() -> float:
	return _radius * CAM_DIST_PER_RADIUS
