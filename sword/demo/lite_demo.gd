extends Node3D
## EDGEFLUX Lite demo: a sword with a trail cuts a training dummy (slash + hit sparks).
## Space: pause. Command line (after --): --quick quits after 8 seconds (test runs).

const PP := preload("res://demo/shared/edgeflux_studio_props.gd")
const DemoWarmup := preload("res://demo/shared/demo_warmup.gd")
const P: String = "res://addons/edgeflux_fx/presets/3d/"
const FULL_URL: String = "https://gennai.itch.io/edgeflux-melee-combat-vfx"

var stage: EdgefluxDemoStage
var sword: Node3D
var slash: EdgefluxSlash3D
var hit: EdgefluxHit3D
var dummy: Node3D
var clock: float = 0.0
var next_cut: float = 0.4
var flip: bool = false
var quick: bool = false
var paused: bool = false


func _ready() -> void:
	quick = OS.get_cmdline_user_args().has("--quick")
	# Kit 15 studio: no shadows (a blob shadow under the dummy), EDGEFLUX's glow.
	stage = EdgefluxDemoStage.new()
	stage.look = EdgefluxDemoStage.LOOK_STUDIO
	stage.glow = true
	add_child(stage)
	PP.glow_levels(stage)
	stage.aim_camera(Vector3(1.9, 2.0, 3.9), Vector3(0.0, 1.2, -0.7), 55.0)
	dummy = PP.dummy(stage, self, Vector3(0.0, 0.0, -1.4))
	sword = PP.sword(stage, self, Vector3(-1.3, 1.3, 0.2), 1.15)
	var trail: EdgefluxWeaponTrail3D = (load(P + "trail_steel.tscn") as PackedScene).instantiate() as EdgefluxWeaponTrail3D
	trail.base_offset = Vector3(0.0, 0.35, 0.0)
	trail.tip_offset = Vector3(0.0, 1.37, 0.0)
	sword.add_child(trail)
	slash = (load(P + "slash_crescent_azure.tscn") as PackedScene).instantiate() as EdgefluxSlash3D
	slash.autoplay = false
	add_child(slash)
	slash.position = Vector3(0.0, 0.3, -0.7)
	hit = (load(P + "hit_spark_steel.tscn") as PackedScene).instantiate() as EdgefluxHit3D
	hit.autoplay = false
	add_child(hit)
	var ui: CanvasLayer = CanvasLayer.new()
	add_child(ui)
	var l: Label = Label.new()
	l.text = "EDGEFLUX Lite  -  weapon trail, slash, hit\nThe full pack adds thrusts, claws, flying slashes, parries, shields, ground slams, charge-ups, dashes and 2D versions."
	l.position = Vector2(24.0, 18.0)
	ui.add_child(l)
	_add_full_link(ui)
	if OS.get_cmdline_user_args().has("--noui"):
		ui.visible = false
	var warm: Node = DemoWarmup.new()
	warm.set("camera", stage.camera)
	warm.set("do_2d", false)
	add_child(warm)


## Small link in the bottom-right corner: opens the full pack's itch.io page in the browser.
func _add_full_link(ui: CanvasLayer) -> void:
	var b: Button = Button.new()
	b.text = "Full version: 33 presets, shields, parries, 2D  >"
	b.tooltip_text = FULL_URL
	b.focus_mode = Control.FOCUS_NONE  # keeps Space for pause
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", 17)
	b.add_theme_color_override("font_color", Color(0.86, 0.9, 1.0))
	b.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0))
	b.add_theme_stylebox_override("normal", _box(Color(0.1, 0.13, 0.22, 0.72), Color(0.6, 0.7, 1.0, 0.35)))
	b.add_theme_stylebox_override("hover", _box(Color(0.17, 0.22, 0.36, 0.9), Color(0.6, 0.8, 1.0, 0.7)))
	b.add_theme_stylebox_override("pressed", _box(Color(0.16, 0.38, 0.62, 0.95), Color(0.6, 0.85, 1.0, 0.9)))
	b.anchor_left = 1.0
	b.anchor_top = 1.0
	b.anchor_right = 1.0
	b.anchor_bottom = 1.0
	b.offset_left = -18.0
	b.offset_top = -18.0
	b.offset_right = -18.0
	b.offset_bottom = -18.0
	b.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	b.grow_vertical = Control.GROW_DIRECTION_BEGIN
	b.pressed.connect(_open_full)
	ui.add_child(b)


func _open_full() -> void:
	var err: Error = OS.shell_open(FULL_URL)
	if err != OK:
		push_warning("Could not open " + FULL_URL)


func _box(bg: Color, border: Color) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 12.0
	sb.content_margin_right = 12.0
	sb.content_margin_top = 6.0
	sb.content_margin_bottom = 6.0
	return sb


func _unhandled_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key and key.pressed and key.keycode == KEY_SPACE:
		paused = not paused


func _process(delta: float) -> void:
	clock += delta
	if quick and clock > 8.0:
		get_tree().quit()
		return
	if paused or clock < next_cut:
		return
	next_cut = clock + 0.9
	flip = not flip
	var tw: Tween = sword.create_tween()
	tw.tween_property(sword, "rotation_degrees", Vector3(10.0, 0.0, -80.0 if flip else 80.0), 0.2)
	tw.tween_property(sword, "rotation_degrees", Vector3(10.0, 0.0, 80.0 if flip else -80.0), 0.18).set_trans(Tween.TRANS_CUBIC)
	slash.rotation_degrees = Vector3(68.0, 0.0, 28.0 if flip else -28.0)
	slash.slash(flip)
	get_tree().create_timer(0.12).timeout.connect(_hit)


func _hit() -> void:
	hit.hit(PP.chest(dummy) + Vector3(randf_range(-0.15, 0.15), 0.0, 0.3), Vector3.BACK)
