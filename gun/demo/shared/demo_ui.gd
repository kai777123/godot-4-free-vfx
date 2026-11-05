class_name MuzzluxDemoUI
extends CanvasLayer
## Demo only: the on-screen UI shared by the MUZZLUX demo scenes.
## Copied from the EDGEFLUX 1.0.1 demo (set_b_1004/project/demo/demo_ui.gd), which is the
## version whose narrow-screen layout was reviewed and fixed; only the accent colour, the
## JavaScript variable name and the class name differ.
## - A help screen (what the demo is, the controls). Shown once when the demo starts and again
##   with H or ?. Clicking it closes it; in a browser that first click also gives the page focus.
## - A translucent band at the top: scene title, one line on what it shows, the code to use it.
## - A bar of buttons at the bottom (each also names its key), so mouse and touch work too.
## - Small or narrow screens (phones, a small browser window, an itch.io embed cut off by a narrow
##   page): the UI is scaled up so the text stays readable, the help screen becomes one compact
##   column (each key stays on the line of what it does, long text wraps), the bottom buttons wrap
##   onto more rows, and everything stays inside the part of the canvas the browser really shows.
## Command line (after --): --no-intro, --quick, --autotest, --hold, --noui, --slot=N or
## --capture=... skip the help screen; --intro forces it. --noui also hides the whole overlay,
## which is how the store GIFs are captured: the SPEC forbids text or UI in them.

signal help_closed

## Hides the whole overlay, for the store GIFs and the cover (they must carry no text).
const NO_UI_ARG: String = "--noui"
## The command line arguments of the automated tests and the captures; they skip the help screen.
const NO_INTRO_ARGS: Array[String] = ["--no-intro", "--quick", "--autotest", "--hold", NO_UI_ARG]

const BASE_W: float = 1280.0
## CSS pixels per UI unit at the 960x540 itch embed. On smaller screens the UI is scaled up to this.
const CSS_PER_UNIT: float = 0.75
## Below this width (in UI units) the header and help switch to their compact layout.
const NARROW_W: float = 900.0
## Below this height (in UI units) the help screen and the playground list get shorter.
const SHORT_H: float = 600.0
const MARGIN: float = 24.0
## The help screen may shrink to this much to fit a short screen (its text stays above ~14 px).
const MIN_HELP_SCALE: float = 0.74
const ACCENT: Color = Color(1.0, 0.74, 0.38)
const TEXT: Color = Color(0.94, 0.96, 1.0)
const DIM: Color = Color(0.72, 0.77, 0.88)
const ICONS: Dictionary = {
	"prev": "<svg xmlns='http://www.w3.org/2000/svg' width='24' height='24'><path d='M17 4 L17 20 L5 12 Z' fill='#eef3ff'/></svg>",
	"next": "<svg xmlns='http://www.w3.org/2000/svg' width='24' height='24'><path d='M7 4 L7 20 L19 12 Z' fill='#eef3ff'/></svg>",
	"pause": "<svg xmlns='http://www.w3.org/2000/svg' width='24' height='24'><rect x='5' y='4' width='5' height='16' rx='1' fill='#eef3ff'/><rect x='14' y='4' width='5' height='16' rx='1' fill='#eef3ff'/></svg>",
	"play": "<svg xmlns='http://www.w3.org/2000/svg' width='24' height='24'><path d='M7 4 L7 20 L20 12 Z' fill='#eef3ff'/></svg>",
	"cursor": "<svg xmlns='http://www.w3.org/2000/svg' width='24' height='24'><path d='M5 3 L5 19 L9 15 L12 21 L15 20 L12 14 L18 14 Z' fill='#eef3ff' stroke='#10131c' stroke-width='1.2'/></svg>",
}
## Web only: watches which part of the canvas the browser shows. An itch.io embed is a fixed
## 960x540 frame, so in a narrow window its right side is cut off and the page scrolls sideways.
## Writes "left,right" (fractions of the canvas width) to window.__mxVis, checked twice a second.
const VIS_JS: String = "(function () { var c = document.getElementById('canvas'); if (!c || !window.IntersectionObserver || window.__mxVisObs) { return; } window.__mxVis = '0,1'; var t = []; for (var i = 0; i <= 50; i++) { t.push(i / 50); } var o = new IntersectionObserver(function (es) { var e = es[es.length - 1]; var b = e.boundingClientRect; var r = e.intersectionRect; if (!e.isIntersecting || b.width <= 0 || r.width <= 0) { return; } window.__mxVis = ((r.left - b.left) / b.width).toFixed(4) + ',' + ((r.right - b.left) / b.width).toFixed(4); }, { threshold: t }); o.observe(c); window.__mxVisObs = o; setInterval(function () { o.unobserve(c); o.observe(c); }, 500); })();"

## The name on the help screen. The descriptive store name is the one the SPEC recommends, and
## it is set in one place so step 10 can swap it for the coined name without touching a scene.
static var card_title: String = "Free Bullet Impact VFX for Godot 4"
## Set once the first help screen of this run has been closed (survives scene changes).
static var intro_done: bool = false

var title_label: Label
var desc_label: Label
var api_label: Label
var status_label: Label
var bar: HFlowContainer
var side: GridContainer
var help: ColorRect
var help_rows: GridContainer
var help_title: Label
var help_sub: Label
var help_start: Label
var help_note: Label
var tip: Label
## The part of the canvas the UI lives in (the part on screen), in UI units, scaled by _k.
var frame: Control
var help_frame: Control
var help_v: VBoxContainer
var top_band: TextureRect
var top_box: VBoxContainer
var bottom_band: ColorRect
var _t: float = 0.0
var _k: float = 1.0
var _help_s: float = 1.0
var _frame_size: Vector2 = Vector2(1280.0, 720.0)
var _vis: Vector2 = Vector2(0.0, 1.0)
var _vis_poll: float = 0.0
## Web only: extra points a scene wants an automated walkthrough to be able to click (the
## shooting range puts its nine panels here, because its camera swings and their screen
## position changes every frame). Name -> position in viewport units.
var targets: Dictionary[String, Vector2] = {}
var _pub_poll: float = 0.0
var _narrow: bool = false
var _short: bool = false
var _icons: Dictionary[String, Texture2D] = {}
var _labels: Dictionary[Button, Label] = {}
var _icon_rects: Dictionary[Button, TextureRect] = {}
var _boxes: Dictionary[Button, HBoxContainer] = {}
var _help_keys: Array[Control] = []
var _help_descs: Array[Label] = []
var _keycap_ls: Array[LabelSettings] = []
var _keycap_base: Array[int] = []


func _init() -> void:
	layer = 10


func _ready() -> void:
	frame = Control.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(frame)
	_build_top()
	_build_bottom()
	_build_side()
	_build_tip()
	_build_help()
	if OS.get_cmdline_user_args().has(NO_UI_ARG):
		visible = false
	get_viewport().size_changed.connect(_layout)
	if OS.has_feature("web"):
		JavaScriptBridge.eval(VIS_JS, true)
	_layout()


## Shows the help screen now if this is the first scene of the run (and no test flag is set).
func start() -> void:
	var skip: bool = false
	for a in OS.get_cmdline_user_args():
		if NO_INTRO_ARGS.has(a) or a.begins_with("--slot=") or a.begins_with("--capture="):
			skip = true
	if OS.get_cmdline_user_args().has("--intro"):
		skip = false
		intro_done = false
	if skip:
		intro_done = true
	if not intro_done:
		show_help()


# --- layout for the screen size ----------------------------------------------------------------

## Works out the UI scale and the visible part of the canvas, then lays every part out for it.
## Web only: writes where every button and every scene target is, in viewport units, to
## window.__mxUI. The bottom bar is an HFlowContainer, so how it wraps depends on the font and
## on how much of the canvas the page really shows - a browser test cannot work the positions
## out in advance, and guessing them makes it click the wrong thing and call the demo broken.
## One viewport unit is (canvas width / 1280) CSS pixels.
func _publish_ui() -> void:
	if not OS.has_feature("web"):
		return
	var parts: PackedStringArray = PackedStringArray()
	for b: Button in _labels:
		if not b.is_visible_in_tree():
			continue
		var r: Rect2 = b.get_global_rect()
		parts.append('"%s":[%d,%d,%d,%d]' % [_labels[b].text.replace("\"", ""),
			roundi(r.position.x), roundi(r.position.y), roundi(r.size.x), roundi(r.size.y)])
	var tp: PackedStringArray = PackedStringArray()
	for k: String in targets:
		tp.append('"%s":[%d,%d]' % [k, roundi(targets[k].x), roundi(targets[k].y)])
	JavaScriptBridge.eval('window.__mxUI = {"buttons":{%s},"targets":{%s},"help":%s};'
		% [",".join(parts), ",".join(tp), "true" if help.visible else "false"], true)


func _layout() -> void:
	if frame == null:
		return
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var win: Vector2 = Vector2(get_window().size)
	if vp.x < 1.0 or vp.y < 1.0 or win.x < 1.0:
		return
	var dpr: float = 1.0
	if OS.has_feature("web"):
		dpr = clampf(DisplayServer.screen_get_scale(), 0.5, 4.0)
	var css: float = win.x / vp.x / dpr
	_k = clampf(CSS_PER_UNIT / maxf(css, 0.01), 1.0, 4.0)
	_frame_size = Vector2((_vis.y - _vis.x) * vp.x / _k, vp.y / _k)
	frame.position = Vector2(_vis.x * vp.x, 0.0)
	frame.scale = Vector2(_k, _k)
	frame.size = _frame_size
	_narrow = _frame_size.x < NARROW_W
	_short = _frame_size.y < SHORT_H
	_layout_top()
	for i in _keycap_ls.size():
		_keycap_ls[i].font_size = _keycap_base[i] + (3 if _narrow else 0)
	side.columns = 2 if _short else 1
	_layout_help()
	_apply_help_frame()


func _layout_top() -> void:
	if _narrow:
		if status_label.get_parent() != top_box:
			status_label.reparent(top_box, false)
		status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	else:
		if status_label.get_parent() != frame:
			status_label.reparent(frame, false)
		status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		status_label.anchor_left = 1.0
		status_label.anchor_right = 1.0
		status_label.anchor_top = 0.0
		status_label.anchor_bottom = 0.0
		status_label.offset_left = -640.0
		status_label.offset_right = -30.0
		status_label.offset_top = 22.0
		status_label.offset_bottom = 22.0
	top_box.custom_minimum_size.x = maxf(200.0, _frame_size.x - 60.0)
	top_box.reset_size()


## The height the header really takes: the laid-out heights of its own labels, added up.
## Not top_box.size.y - a VBoxContainer of autowrapping Labels reports a minimum height
## measured as if each Label were one character wide, which here came out at 7181 px. The
## top band is anchored to that number, so the dark gradient covered the whole screen and
## every 3D scene behind it looked like a different, much darker scene.
func _top_height() -> float:
	var h: float = 0.0
	var shown: int = 0
	for c: Node in top_box.get_children():
		var ct: Control = c as Control
		if ct == null or not ct.visible:
			continue
		h += ct.size.y
		shown += 1
	if shown > 1:
		h += float(top_box.get_theme_constant("separation")) * float(shown - 1)
	return h


## Follows sizes that change after the containers have sorted (wrapped text, wrapped buttons).
func _sync() -> void:
	var content: float = _top_height()
	# Keep the container honest too, so nothing else reads the 7181 px back out of it.
	if not is_equal_approx(top_box.size.y, content):
		top_box.size.y = content
	var tb: float = maxf(96.0, top_box.position.y + content + 20.0)
	if not is_equal_approx(top_band.offset_bottom, tb):
		top_band.offset_bottom = tb
	var bh: float = bar.size.y + 18.0
	if not is_equal_approx(bottom_band.offset_top, -bh):
		bottom_band.offset_top = -bh
	var tip_b: float = -bh - 12.0
	if not is_equal_approx(tip.offset_bottom, tip_b):
		tip.offset_bottom = tip_b
		tip.offset_top = tip_b - 42.0
	var sy: float = maxf(108.0, top_box.position.y + content + 14.0)
	if side.visible and not is_equal_approx(side.position.y, sy):
		side.position.y = sy
	var hide_ui: bool = false
	if help.visible:
		var need: float = help_v.get_combined_minimum_size().y
		var avail: float = _frame_size.y - 2.0 * MARGIN
		var s: float = 1.0
		if need > avail:
			s = maxf(MIN_HELP_SCALE, avail / need)
		if absf(s - _help_s) > 0.002:
			_help_s = s
			_apply_help_frame()
		# On a small screen the help panel would sit on top of the header and the buttons, so they
		# step aside while it is open. On a large screen they stay, dimmed, as before.
		var panel_bottom: float = (_frame_size.y + need * _help_s) * 0.5
		hide_ui = _narrow or _short or panel_bottom > _frame_size.y - bh
	if frame.visible == hide_ui:
		frame.visible = not hide_ui


func _apply_help_frame() -> void:
	help_frame.position = frame.position
	help_frame.scale = frame.scale * _help_s
	help_frame.size = _frame_size / _help_s


## Web: reads which part of the canvas is on screen (see VIS_JS) and lays out again when it moves.
func _read_vis() -> void:
	var r: Variant = JavaScriptBridge.eval("window.__mxVis || ''", true)
	if r == null:
		return
	var parts: PackedStringArray = str(r).split(",")
	if parts.size() != 2:
		return
	var v: Vector2 = Vector2(clampf(parts[0].to_float(), 0.0, 1.0), clampf(parts[1].to_float(), 0.0, 1.0))
	if v.x < 0.01:
		v.x = 0.0
	if v.y > 0.99:
		v.y = 1.0
	if v.y - v.x < 0.15:
		return  # nearly out of view: keep the last layout
	if absf(v.x - _vis.x) > 0.004 or absf(v.y - _vis.y) > 0.004:
		_vis = v
		_layout()


# --- top band ----------------------------------------------------------------------------------

func _build_top() -> void:
	top_band = TextureRect.new()
	var g: Gradient = Gradient.new()
	g.set_color(0, Color(0.02, 0.03, 0.07, 0.88))
	g.set_color(1, Color(0.02, 0.03, 0.07, 0.0))
	g.add_point(0.82, Color(0.02, 0.03, 0.07, 0.84))
	var gt: GradientTexture2D = GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0.0, 0.0)
	gt.fill_to = Vector2(0.0, 1.0)
	gt.width = 4
	gt.height = 64
	top_band.texture = gt
	top_band.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	top_band.stretch_mode = TextureRect.STRETCH_SCALE
	top_band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_band.anchor_right = 1.0
	top_band.offset_bottom = 150.0
	frame.add_child(top_band)
	top_box = VBoxContainer.new()
	top_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_box.position = Vector2(30.0, 14.0)
	top_box.add_theme_constant_override("separation", 0)
	frame.add_child(top_box)
	title_label = _label(top_box, 34, TEXT)
	desc_label = _label(top_box, 23, Color(0.86, 0.9, 1.0))
	api_label = _label(top_box, 19, ACCENT)
	title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	api_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label = _label(frame, 20, DIM)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	status_label.anchor_left = 1.0
	status_label.anchor_right = 1.0
	status_label.offset_left = -640.0
	status_label.offset_right = -30.0
	status_label.offset_top = 22.0


func set_header(title: String, desc: String, api: String, status: String = "") -> void:
	title_label.text = title
	desc_label.text = desc
	api_label.text = api
	api_label.visible = api != ""
	status_label.text = status
	top_box.reset_size()


func set_status(status: String) -> void:
	status_label.text = status


static func renderer_name() -> String:
	match RenderingServer.get_current_rendering_method():
		"forward_plus":
			return "Forward+"
		"mobile":
			return "Mobile"
		"gl_compatibility":
			return "Compatibility"
	return RenderingServer.get_current_rendering_method()


# --- bottom bar ----------------------------------------------------------------------------------

func _build_bottom() -> void:
	bottom_band = ColorRect.new()
	bottom_band.color = Color(0.02, 0.03, 0.07, 0.78)
	bottom_band.anchor_top = 1.0
	bottom_band.anchor_right = 1.0
	bottom_band.anchor_bottom = 1.0
	bottom_band.offset_top = -72.0
	bottom_band.mouse_filter = Control.MOUSE_FILTER_STOP
	frame.add_child(bottom_band)
	# A flow: one centred row when there is room, more rows on a narrow screen. It grows upwards.
	bar = HFlowContainer.new()
	bar.alignment = FlowContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("h_separation", 10)
	bar.add_theme_constant_override("v_separation", 8)
	bar.anchor_top = 1.0
	bar.anchor_right = 1.0
	bar.anchor_bottom = 1.0
	bar.offset_top = -64.0
	bar.offset_bottom = -10.0
	bar.offset_left = 12.0
	bar.offset_right = -12.0
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	frame.add_child(bar)


## Adds a button to the bottom bar. key is the keyboard key it stands for (shown as a key cap).
## icon: "" or one of ICONS. icon_after puts the icon after the text (used for "Next").
func add_button(text: String, key: String, action: Callable, icon: String = "", icon_after: bool = false) -> Button:
	var b: Button = _button(text, key, icon, icon_after, 21, false, 54.0)
	b.pressed.connect(action)
	bar.add_child(b)
	return b


func set_button_text(b: Button, text: String, icon: String = "") -> void:
	_labels[b].text = text
	if icon != "" and _icon_rects.has(b):
		_icon_rects[b].texture = _icon(icon)


# --- side list (playground) ----------------------------------------------------------------------

func _build_side() -> void:
	# One column; two on a short screen, so the list does not run into the buttons at the bottom.
	side = GridContainer.new()
	side.columns = 1
	side.position = Vector2(24.0, 162.0)
	side.add_theme_constant_override("h_separation", 5)
	side.add_theme_constant_override("v_separation", 5)
	side.visible = false
	frame.add_child(side)


func add_side_button(text: String, key: String, action: Callable) -> Button:
	side.visible = true
	var b: Button = _button(text, key, "", false, 19, true)
	b.toggle_mode = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var hb: HBoxContainer = _boxes[b]
	hb.alignment = BoxContainer.ALIGNMENT_BEGIN
	b.pressed.connect(action)
	side.add_child(b)
	return b


func select_side(index: int) -> void:
	var i: int = 0
	for c in side.get_children():
		var b: Button = c as Button
		if b:
			b.set_pressed_no_signal(i == index)
		i += 1
	_fit_side()


func _fit_side() -> void:
	var w: float = 0.0
	for c in side.get_children():
		var b: Button = c as Button
		if b:
			w = maxf(w, b.custom_minimum_size.x)
	side.custom_minimum_size.x = w


# --- tip (a pulsing line above the buttons) -------------------------------------------------------

func _build_tip() -> void:
	tip = _label(frame, 28, Color(1.0, 0.86, 0.45))
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.anchor_top = 1.0
	tip.anchor_bottom = 1.0
	tip.anchor_right = 1.0
	tip.offset_left = 16.0
	tip.offset_right = -16.0
	tip.offset_top = -126.0
	tip.offset_bottom = -84.0
	tip.grow_vertical = Control.GROW_DIRECTION_BEGIN
	tip.visible = false


func show_tip(text: String) -> void:
	tip.text = text
	tip.visible = true


func hide_tip() -> void:
	tip.visible = false


# --- help screen ---------------------------------------------------------------------------------

func _build_help() -> void:
	help = ColorRect.new()
	help.color = Color(0.015, 0.02, 0.05, 0.84)
	help.set_anchors_preset(Control.PRESET_FULL_RECT)
	help.mouse_filter = Control.MOUSE_FILTER_STOP
	help.visible = false
	help.gui_input.connect(_on_help_input)
	add_child(help)
	# The dimming covers the whole canvas; the panel sits in the part of it that is on screen.
	help_frame = Control.new()
	help_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	help.add_child(help_frame)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	help_frame.add_child(center)
	help_v = VBoxContainer.new()
	var v: VBoxContainer = help_v
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 8)
	center.add_child(v)
	help_title = _label(v, 58, TEXT)
	help_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help_title.text = card_title
	help_sub = _label(v, 28, Color(0.86, 0.9, 1.0))
	help_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help_sub.custom_minimum_size.x = 1080.0
	var gap: Control = Control.new()
	gap.custom_minimum_size.y = 4.0
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(gap)
	var rows_center: CenterContainer = CenterContainer.new()
	rows_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(rows_center)
	# Two columns, key caps | what they do. Each key stays on the line of its description; on a
	# narrow screen the descriptions wrap instead of running off the edge.
	help_rows = GridContainer.new()
	help_rows.columns = 2
	help_rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	help_rows.add_theme_constant_override("h_separation", 22)
	help_rows.add_theme_constant_override("v_separation", 6)
	rows_center.add_child(help_rows)
	help_note = _label(v, 22, DIM)
	help_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var gap2: Control = Control.new()
	gap2.custom_minimum_size.y = 6.0
	gap2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(gap2)
	var start_row: HBoxContainer = HBoxContainer.new()
	start_row.alignment = BoxContainer.ALIGNMENT_CENTER
	start_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	start_row.add_theme_constant_override("separation", 12)
	v.add_child(start_row)
	var cur: TextureRect = TextureRect.new()
	cur.texture = _icon("cursor")
	cur.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cur.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	cur.custom_minimum_size = Vector2(40.0, 40.0)
	cur.mouse_filter = Control.MOUSE_FILTER_IGNORE
	start_row.add_child(cur)
	help_start = _label(start_row, 36, ACCENT)
	help_start.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


## subtitle: what the demo is. rows: [[key, key...], "what it does"] pairs. note: one extra line.
func set_help(subtitle: String, rows: Array, note: String) -> void:
	help_sub.text = subtitle
	help_note.text = note
	for c in help_rows.get_children():
		help_rows.remove_child(c)
		c.queue_free()
	_help_keys.clear()
	_help_descs.clear()
	for r: Variant in rows:
		var row: Array = r
		var keys: Array = row[0]
		var kb: HBoxContainer = HBoxContainer.new()
		kb.alignment = BoxContainer.ALIGNMENT_END
		kb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		kb.add_theme_constant_override("separation", 6)
		var first: bool = true
		for k: Variant in keys:
			if not first:
				_label(kb, 22, DIM).text = "/"
			kb.add_child(_keycap(str(k), 22))
			first = false
		help_rows.add_child(kb)
		var what: Label = _label(help_rows, 26, TEXT)
		what.text = str(row[1])
		_help_keys.append(kb)
		_help_descs.append(what)
	_layout_help()


## Fits the help panel into the frame width: the subtitle, descriptions, note and the start line
## wrap only when they would not fit on one line.
func _layout_help() -> void:
	var avail: float = _frame_size.x - 2.0 * MARGIN
	help_title.text = card_title
	# Three sizes, not two: the descriptive product name is long enough to wrap to two lines
	# on a 640-wide screen, and two lines of title pushed the start line off the bottom.
	help_title.label_settings.font_size = 34 if (_short and _narrow) else (44 if _short else 58)
	help_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wrap_if_needed(help_title, avail)
	help_v.add_theme_constant_override("separation", 4 if _short else 8)
	help_rows.add_theme_constant_override("v_separation", 3 if _short else 6)
	var hsep: float = 14.0 if _narrow else 22.0
	help_rows.add_theme_constant_override("h_separation", int(hsep))
	help_sub.custom_minimum_size.x = minf(1080.0, avail)
	var kw: float = 0.0
	for kb in _help_keys:
		kw = maxf(kw, kb.get_combined_minimum_size().x)
	var dw: float = 0.0
	for d in _help_descs:
		dw = maxf(dw, _natural_w(d))
	var wrap: bool = kw + hsep + dw > avail
	for d in _help_descs:
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
		d.custom_minimum_size.x = maxf(140.0, avail - kw - hsep) if wrap else 0.0
	_wrap_if_needed(help_note, avail)
	_wrap_if_needed(help_start, avail - 52.0)


func _wrap_if_needed(l: Label, w: float) -> void:
	var wrap: bool = _natural_w(l) > w
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	l.custom_minimum_size.x = maxf(100.0, w) if wrap else 0.0


## Width of a label's text on one line.
func _natural_w(l: Label) -> float:
	var mode: TextServer.AutowrapMode = l.autowrap_mode
	var cm: Vector2 = l.custom_minimum_size
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.custom_minimum_size = Vector2.ZERO
	var w: float = l.get_minimum_size().x
	l.autowrap_mode = mode
	l.custom_minimum_size = cm
	return w


func show_help() -> void:
	help_start.text = "Click or tap anywhere to start" if not intro_done else "Click or tap anywhere to close"
	_layout_help()
	help.visible = true


func hide_help() -> void:
	if not help.visible:
		return
	help.visible = false
	intro_done = true
	if OS.has_feature("web"):
		# The first click already focuses the canvas; this makes sure keys reach the demo inside
		# an iframe (itch.io) without a second click.
		JavaScriptBridge.eval("window.focus(); var c = document.getElementById('canvas'); if (c) { c.focus(); }", true)
	help_closed.emit()


func is_help_open() -> bool:
	return help.visible


func _on_help_input(event: InputEvent) -> void:
	# Close on release, so the press and the touch that came with it are used up here and do not
	# also strike in the playground.
	var mb: InputEventMouseButton = event as InputEventMouseButton
	if mb and not mb.pressed:
		hide_help()
	help.accept_event()


func _input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if help.visible:
		hide_help()
		get_viewport().set_input_as_handled()
	elif key.keycode == KEY_H or key.keycode == KEY_QUESTION or key.unicode == 63:
		show_help()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_t += delta
	if help.visible:
		help_start.modulate.a = 0.65 + 0.35 * sin(_t * 3.5)
	if tip.visible:
		tip.modulate.a = 0.7 + 0.3 * sin(_t * 3.5)
	if OS.has_feature("web"):
		_vis_poll -= delta
		if _vis_poll <= 0.0:
			_vis_poll = 0.25
			_read_vis()
		_pub_poll -= delta
		if _pub_poll <= 0.0:
			_pub_poll = 0.2
			_publish_ui()
	_sync()


# --- helpers -------------------------------------------------------------------------------------

func _label(parent: Node, size: int, color: Color) -> Label:
	var l: Label = Label.new()
	var ls: LabelSettings = LabelSettings.new()
	ls.font_size = size
	ls.font_color = color
	ls.outline_size = maxi(4, int(float(size) / 6.0))
	ls.outline_color = Color(0.0, 0.0, 0.0, 0.8)
	l.label_settings = ls
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


## track: the key cap grows a little on a narrow screen (the small ones on the buttons).
func _keycap(text: String, size: int, track: bool = false) -> PanelContainer:
	var p: PanelContainer = PanelContainer.new()
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.85, 0.89, 1.0, 0.14)
	sb.border_color = Color(0.85, 0.89, 1.0, 0.6)
	sb.set_border_width_all(1)
	sb.border_width_bottom = 3
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 8.0
	sb.content_margin_right = 8.0
	sb.content_margin_top = 1.0
	sb.content_margin_bottom = 2.0
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var l: Label = Label.new()
	var ls: LabelSettings = LabelSettings.new()
	ls.font_size = size
	ls.font_color = TEXT
	l.label_settings = ls
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.custom_minimum_size.x = float(size) * 0.7
	p.add_child(l)
	if track:
		_keycap_ls.append(ls)
		_keycap_base.append(size)
		if _narrow:
			ls.font_size = size + 3
	return p


## min_h: the button height (0: from the font size).
func _button(text: String, key: String, icon: String, icon_after: bool, size: int, key_first: bool = false, min_h: float = 0.0) -> Button:
	var b: Button = Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_stylebox_override("normal", _box(Color(0.1, 0.13, 0.22, 0.78), Color(0.6, 0.7, 1.0, 0.35)))
	b.add_theme_stylebox_override("hover", _box(Color(0.17, 0.22, 0.36, 0.9), Color(0.6, 0.8, 1.0, 0.7)))
	b.add_theme_stylebox_override("pressed", _box(Color(0.16, 0.38, 0.62, 0.95), Color(0.6, 0.85, 1.0, 0.9)))
	b.add_theme_stylebox_override("hover_pressed", _box(Color(0.2, 0.44, 0.7, 0.95), Color(0.7, 0.9, 1.0, 1.0)))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var hb: HBoxContainer = HBoxContainer.new()
	hb.set_anchors_preset(Control.PRESET_FULL_RECT)
	hb.offset_left = 12.0
	hb.offset_right = -12.0
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 8)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(hb)
	var tr: TextureRect = null
	if icon != "":
		tr = TextureRect.new()
		tr.texture = _icon(icon)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = Vector2(float(size), float(size))
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_icon_rects[b] = tr
	if key != "" and key_first:
		hb.add_child(_keycap(key, size - 4, true))
	if tr and not icon_after:
		hb.add_child(tr)
	var l: Label = Label.new()
	var ls: LabelSettings = LabelSettings.new()
	ls.font_size = size
	ls.font_color = TEXT
	l.label_settings = ls
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(l)
	if tr and icon_after:
		hb.add_child(tr)
	if key != "" and not key_first:
		hb.add_child(_keycap(key, size - 4, true))
	_labels[b] = l
	_boxes[b] = hb
	var h: float = min_h if min_h > 0.0 else float(size) + (16.0 if key_first else 26.0)
	var fit: Callable = func() -> void:
		b.custom_minimum_size = Vector2(hb.get_combined_minimum_size().x + 24.0, h)
	hb.minimum_size_changed.connect(fit)
	b.ready.connect(fit, CONNECT_DEFERRED)
	b.custom_minimum_size.y = h
	return b


func _box(bg: Color, border: Color) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(9)
	return sb


func _icon(name: String) -> Texture2D:
	if _icons.has(name):
		return _icons[name]
	var img: Image = Image.new()
	var err: Error = img.load_svg_from_string(str(ICONS[name]), 2.0)
	var tex: Texture2D = null
	if err == OK:
		tex = ImageTexture.create_from_image(img)
	_icons[name] = tex
	return tex
