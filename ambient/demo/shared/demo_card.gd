class_name AtmoluxDemoCard
extends RefCounted
## Where the info card of a demo scene sits and how big its text is. Demo code, not part
## of the addon, and no state: two static calls on the shared UI.
##
## Step 7's look sheet showed the card as a slab across the top left, over the very
## window the beam came from (slots 1 and 5) and over two lines of description. Step 8
## (t1): the text is 26 / 19 / 18 px instead of 34 / 22 / 18, every description is one
## short line, and a scene whose effect starts in the top left puts the card in the
## right corner instead. Nothing goes below 18 px (demo rule 7).
##
##   AtmoluxDemoCard.shrink(ui)        once, when the UI is built
##   AtmoluxDemoCard.place(ui, true)   per slot; true = the top right corner

const DemoUi := preload("res://demo/shared/demo_ui.gd")

const MARGIN: float = 16.0
const TITLE_SIZE: int = 26
const DESC_SIZE: int = 19
const CODE_SIZE: int = 18


## Smaller card text. Called once, after the UI node is added.
static func shrink(ui: DemoUi) -> void:
	if ui == null or ui.title_label == null:
		return
	ui.title_label.add_theme_font_size_override(&"font_size", TITLE_SIZE)
	ui.desc_label.add_theme_font_size_override(&"font_size", DESC_SIZE)
	ui.code_label.add_theme_font_size_override(&"font_size", CODE_SIZE)


## Puts the card in the left or the right top corner. Call it every frame (it is a
## compare and an assignment): the column's width changes with the caption and the
## frame's width changes with the window and with how much of the canvas the browser
## shows.
static func place(ui: DemoUi, right: bool) -> void:
	if ui == null or ui.left_column == null or ui.frame == null:
		return
	var x: float = MARGIN
	if right:
		var w: float = ui.left_column.get_combined_minimum_size().x
		x = maxf(MARGIN, ui.frame.size.x - w - MARGIN)
	if not is_equal_approx(ui.left_column.position.x, x):
		ui.left_column.position.x = x
