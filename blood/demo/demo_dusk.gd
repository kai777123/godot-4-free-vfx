class_name VulnaluxDemoDusk
extends RefCounted
## Demo only: VULNALUX's stage light - the kit courtyard at dusk (SPEC "カバーの 1 コマ目":
## a dark courtyard at dusk). Built on the kit's night look (torches and braziers burning, dark
## stone) with a dusk sky, a low warm sun behind the subject for a rim on the body and the wet
## blood, and a cool, low ambient. A lit brazier at the front left is the key light the wet
## blood reflects (a real flame, not a light from nowhere).

const SKY_TOP: Color = Color(0.05, 0.075, 0.17)
const SKY_HORIZON: Color = Color(0.62, 0.3, 0.16)


static func apply(stage: VulnaluxDemoStage) -> void:
	stage.set_look(VulnaluxDemoStage.LOOK_DUNGEON_NIGHT)
	stage._sky(SKY_TOP, SKY_HORIZON, Color(0.14, 0.1, 0.09), Color(0.03, 0.03, 0.035), 5.0)
	stage._sun(Color(1.0, 0.56, 0.3), 0.85, Vector3(-17.0, 158.0, 0.0))
	stage._ambient(Color(0.34, 0.4, 0.58), 0.42)
	stage._stone(Color(0.27, 0.26, 0.25), Color(0.11, 0.105, 0.1), Color(0.3, 0.285, 0.27), Color(0.13, 0.125, 0.12),
		Color(0.36, 0.34, 0.32))
	stage._apply_light()
	# Steady torches and braziers (desk k59, 2026-10-23): no breathing of the floor and the walls.
	stage.flame_flicker = false


## The key brazier at `at` (front left of the subject by default).
static func key_brazier(stage: VulnaluxDemoStage, at: Vector3 = Vector3(-1.35, 0.0, 1.05)) -> Node3D:
	return stage.brazier(at, null, true)
