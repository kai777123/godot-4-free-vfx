class_name TerraluxDemoView
extends RefCounted
## Demo only: what TERRALUX adds on top of the shared studio stage (kit 15, LOOK_STUDIO).
##
## SPEC_look_1128 section 7 (2026-11-29): the demos no longer stand in the black studio.
## `open_sky("dusk")` hides the studio sweep and its key light, puts the 160 m
## `terralux_ground` floor and the far rocks under the scene and hands the light over to
## TerraluxDemoSky. Everything below then works on the outdoor stage instead: `set_theme`
## paints the big floor, `floor_colour` returns the outdoor albedo, `frame_effect` places a
## 40 degree camera with the horizon a fifth from the top, and `palette_outdoor` is the
## palette the effects take. The studio path is kept as it was for `showcase_2d`, which is
## 2D and has no sky.
##
## The kit's stage is a dark satin floor curving up into a back wall. A ground pack needs the
## floor to be ground: a crack is a groove darker than the floor, a lip is lighter, and neither
## exists on a floor that is nearly black. So this class keeps the four ground themes of the old
## yard stage (their screen brightness, hue and palettes) and paints the studio's one floor sheet
## in the theme's colour. Nothing is added to the scene: the floor is the kit's own sweep
## (same mesh, same shader), so the cracks the pack draws on it sit on a surface that exists, and
## there is no second lit material to compile.
##
##   var view := TerraluxDemoView.new(stage)     # stage.look = LOOK_STUDIO before add_child
##   view.set_theme(&"STONE_YARD")
##   view.frame_effect(2.75)

const THEME_SCREEN_L: Dictionary = {
	&"STONE_YARD": 0.23,
	&"DIRT_FIELD": 0.13,
	&"SAND_FLATS": 0.62,
	&"STONE_HALL": 0.09,
}

## Kit 16/17 (11/06): the studio floor is matte and its lights are tamed, so the gains of the kit-15 glossy floor (2.1-2.3)
## made every floor white; re-measured on the screen (stone 0.22, dirt 0.17, sand 0.46 sRGB mean, as published).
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
		"studio_gain": 0.59,
		"hue": Color(0.80, 0.86, 1.0), "dust_hue": Color(1.0, 0.84, 0.62),
		"albedo": Color(0.233, 0.250, 0.291), "albedo_compat": Color(0.195, 0.210, 0.244),
		"sun": 1.2, "ambient": 0.5,
		"sky_top": Color(0.016, 0.020, 0.030), "sky_bottom": Color(0.058, 0.064, 0.082),
	},
	&"DIRT_FIELD": {
		"studio_gain": 0.54,
		"hue": Color(1.0, 0.88, 0.76),
		"albedo": Color(0.241, 0.195, 0.149), "albedo_compat": Color(0.197, 0.161, 0.125),
		"sun": 1.15, "ambient": 0.55,
		"sky_top": Color(0.020, 0.024, 0.034), "sky_bottom": Color(0.075, 0.079, 0.092),
	},
	&"SAND_FLATS": {
		"studio_gain": 0.8,
		"hue": Color(1.0, 0.92, 0.72),
		"albedo": Color(0.551, 0.508, 0.398), "albedo_compat": Color(0.379, 0.348, 0.272),
		"sun": 1.3, "ambient": 0.85,
		"sky_top": Color(0.17, 0.23, 0.34), "sky_bottom": Color(0.40, 0.44, 0.50),
	},
	&"STONE_HALL": {
		"studio_gain": 0.56,
		"hue": Color(0.94, 0.95, 1.0),
		"albedo": Color(0.201, 0.203, 0.212), "albedo_compat": Color(0.215, 0.216, 0.226),
		"sun": 0.45, "ambient": 0.45,
		"sky_top": Color(0.012, 0.014, 0.018), "sky_bottom": Color(0.042, 0.045, 0.052),
	},
}


## SPEC_look_1128 section 7: the albedo of the big floor outdoors, per theme. The studio's
## `albedo` above is a number measured against one tamed spot in a black room; under a 2.6
## sun and AgX at exposure 3 the same number is a white floor. These are the reflectances
## the four grounds really have (paved stone 0.32, soil 0.30, dry sand 0.45, dark stone
## 0.26), and what checks them is section 7's exposure band: the median 8 bit Y of the
## sunlit floor, soil 95 to 150, stone and sand 130 to 190.
const OUT_ALBEDO: Dictionary = {
	&"STONE_YARD": Color(0.336, 0.361, 0.419),
	&"DIRT_FIELD": Color(0.330, 0.290, 0.250),
	&"SAND_FLATS": Color(0.455, 0.418, 0.327),
	&"STONE_HALL": Color(0.258, 0.260, 0.272),
}
## The ground table row (TerraluxSurfaces.IDS) the big floor is drawn as, per theme: the
## floor shader's own grain, so a dirt field is soil and a sand flat is sand.
##
## The two stone themes take **gravel**, not `stone`. Indoors the stone row's courses were
## a paved yard, 18 m of it; on a 160 m floor under a sky the same row is a perfectly
## regular grid of equal slabs running to the horizon, which is the "grid" the gate throws
## a shot out for, and a paved plain is not a place either. The effects still hit `stone`
## (that is what their captions and presets say) - this is only what the ground around them
## is made of.
const OUT_SURFACE: Dictionary = {
	&"STONE_YARD": 3, &"DIRT_FIELD": 0, &"SAND_FLATS": 2, &"STONE_HALL": 3,
}

## The outdoor camera (section 7): fov 40, the horizon inside the top fifth of the frame,
## the effect's own width 50 to 65 % of the frame's.
const OUT_FOV: float = 40.0
## Where the middle of the effect sits, as a share of the frame's height from the top. The
## camera's pitch comes out of this and the elevation, instead of being fixed.
##
## **Section 7's three numbers do not all fit.** Hold the pitch at the 12.3 degrees that
## puts the horizon exactly a fifth from the top, and the bottom edge of the frame then
## looks down at 32.3 degrees and lands at 1.58 times the camera's height - which with an
## elevation of 24 to 32 degrees is in front of the effect, so its near third falls out of
## the frame. The higher the camera, the worse it gets (at 32 degrees the middle of the
## effect is at 94 % of the frame height). What is kept here is the two things the shots
## are measured on - the horizon inside the top fifth and the width - and the elevation
## band is the one that gives: 24 to 26 degrees is as high as the camera can stand and
## still have the whole effect in the picture. See STATE.md's open question for step 6.
const OUT_CENTRE_V: float = 0.70
const OUT_ELEV_MIN: float = 21.0
const OUT_ELEV_MAX: float = 27.0
const OUT_ELEV_DEG: float = 25.0
## The share of the frame's width the effect takes. The middle of section 7's 50 to 65 %.
const OUT_FILL: float = 0.575

## The camera: eye level 12 degrees above the floor, fov 56, 2.4 x the radius away, the middle of
## the effect at 62 % of the frame height (the frame the hero look was frozen on, PASS.md step 06).
const CAM_ELEVATION_DEG: float = 12.0
const CAM_FOV: float = 56.0
const CAM_CENTER_Y: float = 0.62
const CAM_DIST_PER_RADIUS: float = 2.4
## Where the key comes from in the studio (the kit's front-left spot): the dust shader lights its
## puffs with it (`Terralux.sun_direction`).
const KEY_FROM: Vector3 = Vector3(-3.0, 4.6, 3.9)

var stage: TerraluxDemoStage
## True once open_sky() has been called: the outdoor stage of SPEC_look_1128 section 7.
var outdoor: bool = false
var _theme: StringName = &"DIRT_FIELD"
var _sky_look: String = "dusk"
var _big_floor: MeshInstance3D
var _rock_mat: ShaderMaterial
var _out_dist: float = 0.0
var _out_elev: float = OUT_ELEV_DEG
var _out_horizon: float = 0.0
## A per-scene brightness factor on the floor (the nine-grounds scene needs a lighter floor to read nine small slams).
var floor_mul: float = 1.0
var _radius: float = 3.2


func _init(s: TerraluxDemoStage) -> void:
	stage = s
	if stage.look != TerraluxDemoStage.LOOK_STUDIO:
		stage.look = TerraluxDemoStage.LOOK_STUDIO


## SPEC_look_1128 section 7: swaps the black studio for the outdoor stage. `look` is
## "dusk" or "noon". Call it once, after the stage is in the tree (its _ready builds the
## studio and the environment this overrides), and before the first set_theme().
##
## The studio's own node is hidden rather than deleted: it is a managed kit file's work
## (demo_kit.managed), it holds the key light as well as the sweep, and the warm-up's
## first-visit material swap still walks it. Hiding a Node3D takes its lights with it.
func open_sky(look: String = "dusk") -> void:
	outdoor = true
	_sky_look = look
	var studio: Variant = stage.get(&"_studio_root")
	if studio is Node3D:
		var studio_root: Node3D = studio
		studio_root.visible = false
	if stage.ground != null:
		# The kit's 90 m plane sits at y = 0 too: two floors in the same place is z-fighting.
		stage.ground.visible = false
	TerraluxDemoSky.apply(stage, look, 0.0)
	var row: int = OUT_SURFACE.get(_theme, 0)
	_big_floor = TerraluxDemoSky.make_floor(stage, row, floor_colour())


## The evening or the noon light, per scene (section 7 lists which scene gets which). The
## sky, the sun and the fog are rebuilt; the floor and the rocks stay where they are.
func sky_look(look: String) -> void:
	if not outdoor or look == _sky_look:
		return
	_sky_look = look
	TerraluxDemoSky.apply(stage, look, 0.0)


func get_sky_look() -> String:
	return _sky_look


## Paints the studio's floor in this theme's colour.
func set_theme(id: StringName) -> void:
	_theme = id if THEMES.has(id) else &"DIRT_FIELD"
	if outdoor:
		_set_theme_outdoor()
		return
	var c: Color = floor_colour()
	var m: Variant = stage.get(&"_studio_mat")
	if m is ShaderMaterial:
		var sm: ShaderMaterial = m
		sm.set_shader_parameter("side_color", c)
		# The kit sinks the floor into its far colour within 9 m; a ground pack wants the floor
		# to stay ground across the whole frame.
		sm.set_shader_parameter("sweep_floor_fade", 40.0)
		sm.set_shader_parameter("sweep_far", c * 0.55)
		var q: Variant = stage.get(&"_quick")
		if q is Dictionary:
			var qd: Dictionary = q
			var qm: Variant = qd.get(sm.get_instance_id())
			if qm is ShaderMaterial:
				var qs: ShaderMaterial = qm
				qs.set_shader_parameter("side_color", c)


## The outdoor floor: the theme's albedo and the ground row it is drawn as.
func _set_theme_outdoor() -> void:
	if _big_floor != null and _big_floor.material_override is ShaderMaterial:
		var m: ShaderMaterial = _big_floor.material_override
		m.set_shader_parameter("ground_color", floor_colour())
		m.set_shader_parameter("surface", OUT_SURFACE.get(_theme, 0))


func get_theme_id() -> StringName:
	return _theme


## What the floor sheet is painted: the theme's measured albedo times the studio's gain.
func floor_colour() -> Color:
	var row: Dictionary = THEMES.get(_theme, THEMES[&"DIRT_FIELD"])
	if outdoor:
		# One albedo for all three renderers: the sky, the sun and the tone mapping are the
		# same numbers everywhere, so the floor does not need a per-renderer correction the
		# way the studio's tamed spot did.
		var o: Color = OUT_ALBEDO.get(_theme, OUT_ALBEDO[&"DIRT_FIELD"])
		return Color(minf(o.r * floor_mul, 1.0), minf(o.g * floor_mul, 1.0),
			minf(o.b * floor_mul, 1.0))
	var key: String = "albedo_compat" if is_compatibility() else "albedo"
	var c: Color = row[key]
	var gain: float = 1.0
	gain = row.get("studio_gain", 1.0) * floor_mul
	return Color(minf(c.r * gain, 1.0), minf(c.g * gain, 1.0), minf(c.b * gain, 1.0))


## The palette a theme's floor asks for: the ground colour at the theme's own brightness,
## with the groove and the lip pulled apart in value from it. The demo and both look
## harnesses build their palettes here, so a node on the sand theme is the same colour in
## the browser demo, in the showcase and in the measured shots.
static func palette_for(theme: StringName) -> TerraluxPalette:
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
	var pal: TerraluxPalette = TerraluxPalette.new()
	pal.ground = ground
	# The groove and the lip are built from the floor's own colour, pulled apart in value.
	# The palette itself enforces the minimum drop and rise (terralux_palette.gd).
	pal.shadow = Color.from_hsv(ground.h, ground.s * 0.95, ground.v * 0.22)
	pal.lip = Color.from_hsv(ground.h, ground.s * 0.72,
		minf(ground.v * 1.9, ground.v + 0.22))
	# The cloud belongs to the floor it came off: a dark hall does not throw up a white
	# one. The ground row's own dust colour is mixed in by the shader.
	pal.dust = Color(minf(warm.r * 2.1, 1.0), minf(warm.g * 2.1, 1.0),
		minf(warm.b * 2.1, 1.0), 0.52)
	pal.debris = warm * 1.3
	pal.mark = Color(ground.r * 0.4, ground.g * 0.4, ground.b * 0.4, 0.75)
	pal.emission = 0.0
	return pal


## The palette the effects take on the outdoor stage: palette_for()'s hues, moved onto the
## theme's outdoor albedo, so a groove is still a shade of the floor it is cut into and the
## cloud is still the colour of what came out of it. Only the level changes - the studio's
## floor is a fifth as bright as a field in the evening sun.
static func palette_outdoor(theme: StringName) -> TerraluxPalette:
	var pal: TerraluxPalette = palette_for(theme)
	var want: Color = OUT_ALBEDO.get(theme, OUT_ALBEDO[&"DIRT_FIELD"])
	var l_old: float = 0.2126 * pal.ground.r + 0.7152 * pal.ground.g + 0.0722 * pal.ground.b
	var l_new: float = 0.2126 * want.r + 0.7152 * want.g + 0.0722 * want.b
	var k: float = l_new / maxf(l_old, 0.001)
	pal.ground = want
	pal.shadow = Color.from_hsv(want.h, want.s * 0.95, want.v * 0.22)
	pal.lip = Color.from_hsv(want.h, want.s * 0.72,
		minf(want.v * 1.9, want.v + 0.22))
	pal.dust = Color(minf(pal.dust.r * k, 1.0), minf(pal.dust.g * k, 1.0),
		minf(pal.dust.b * k, 1.0), pal.dust.a)
	pal.debris = Color(minf(pal.debris.r * k, 1.0), minf(pal.debris.g * k, 1.0),
		minf(pal.debris.b * k, 1.0))
	pal.mark = Color(want.r * 0.4, want.g * 0.4, want.b * 0.4, pal.mark.a)
	return pal


## The palette this view's scene is standing in: outdoors the one above, in the studio the
## one the studio was measured for. Every demo node's colour comes through here.
func palette() -> TerraluxPalette:
	return palette_outdoor(_theme) if outdoor else palette_for(_theme)


static func key_direction() -> Vector3:
	return KEY_FROM.normalized()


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


## Target screen brightness of the bare floor for the current theme.
func target_screen_l() -> float:
	var v: float = 0.18
	v = THEME_SCREEN_L.get(_theme, 0.18)
	return v


## Puts the camera where an effect of `radius` metres fills the frame, with the middle of the
## effect at CAM_CENTER_Y. `elevation_deg` below 0 is the stage's 12 degrees.
func frame_effect(radius: float, center: Vector3 = Vector3.ZERO,
		elevation_deg: float = -1.0) -> void:
	_radius = maxf(radius, 0.1)
	if outdoor:
		_frame_outdoor(center, elevation_deg)
		return
	var dist: float = _radius * CAM_DIST_PER_RADIUS
	var el: float = deg_to_rad(elevation_deg if elevation_deg >= 0.0 else CAM_ELEVATION_DEG)
	var pos: Vector3 = center + Vector3(0.0, sin(el), cos(el)) * dist
	var to_center: Vector3 = (center - pos).normalized()
	var off_ndc: float = 1.0 - 2.0 * CAM_CENTER_Y
	var lift: float = atan(absf(off_ndc) * tan(deg_to_rad(CAM_FOV * 0.5)))
	var right: Vector3 = to_center.cross(Vector3.UP).normalized()
	if right.length_squared() < 0.5:
		right = Vector3.RIGHT
	var aim: Vector3 = to_center.rotated(right, lift if off_ndc < 0.0 else -lift)
	stage.aim_camera(pos, pos + aim * dist, CAM_FOV)


## SPEC_look_1128 section 7's camera.
##
##   pitch     the elevation less the angle that puts the middle of the effect at
##             OUT_CENTRE_V of the frame's height. The horizon then lands at
##             tan(pitch) / tan(fov / 2) of the half height above the middle, which this
##             prints (camera_note) so the shots can be checked against the top fifth.
##   distance  solved from the width, which is the one thing section 7 measures:
##             half the frame's width at the effect = tan(h_fov / 2) * L, and
##             L = dist * cos(elev - pitch), so radius = OUT_FILL * tan(h_fov / 2) * L.
func _frame_outdoor(center: Vector3, elevation_deg: float) -> void:
	var el_deg: float = clampf(elevation_deg if elevation_deg >= 0.0 else OUT_ELEV_DEG,
		OUT_ELEV_MIN, OUT_ELEV_MAX)
	var el: float = deg_to_rad(el_deg)
	var tan_v: float = tan(deg_to_rad(OUT_FOV * 0.5))
	var tan_h: float = tan_v * _aspect()
	# how far below the camera's own axis the middle of the effect has to sit
	var drop: float = atan((2.0 * OUT_CENTRE_V - 1.0) * tan_v)
	var pitch: float = el - drop
	var k: float = OUT_FILL * tan_h * cos(drop)
	var dist: float = _radius / maxf(k, 0.02)
	var pos: Vector3 = center + Vector3(0.0, sin(el), cos(el)) * dist
	var aim: Vector3 = Vector3(0.0, -sin(pitch), -cos(pitch))
	var cam: Camera3D = stage.aim_camera(pos, pos + aim * dist, OUT_FOV)
	cam.far = maxf(cam.far, 400.0)
	_out_dist = dist
	_out_elev = el_deg
	# where the horizon lands, as a share of the frame's height from the top (want < 0.2)
	_out_horizon = 0.5 - 0.5 * tan(pitch) / tan_v


## The frame's aspect ratio. The window's while there is one, so the framing follows a
## browser that has been resized; the project's 16:9 under `--headless`, where the root
## viewport reports a square (1280 x 1280) and the window 64 x 64 and nothing is drawn
## anyway - the headless 0/0/0 runs would otherwise place the camera twice as far out as
## the windowed captures every number in section 7 is measured on.
func _aspect() -> float:
	if DisplayServer.get_name() != "headless" and stage != null and stage.is_inside_tree():
		var vp: Viewport = stage.get_viewport()
		if vp != null:
			var sz: Vector2 = vp.get_visible_rect().size
			if sz.x > 1.0 and sz.y > 1.0:
				return sz.x / sz.y
	var w: float = ProjectSettings.get_setting("display/window/size/viewport_width", 1280)
	var h: float = ProjectSettings.get_setting("display/window/size/viewport_height", 720)
	return w / maxf(h, 1.0)


## What the last frame_effect() settled on, for the measuring harness's log line.
func camera_note() -> String:
	if not outdoor:
		return "studio r=%.2f d=%.2f" % [_radius, _radius * CAM_DIST_PER_RADIUS]
	return "outdoor r=%.2f d=%.2f elev=%.1f fov=%.0f fill=%.3f horizon=%.3f" % [_radius,
		_out_dist, _out_elev, OUT_FOV, OUT_FILL, _out_horizon]


func get_camera_distance() -> float:
	if outdoor:
		return _out_dist
	return _radius * CAM_DIST_PER_RADIUS
