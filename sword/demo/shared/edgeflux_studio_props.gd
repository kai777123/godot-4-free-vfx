extends RefCounted
## EDGEFLUX's training dummies and swords for the studio stage (shared demo kit 15,
## LOOK_STUDIO). Demo only.
##
## The dummy is the kit's smooth white mannequin on a StaticBody3D with a capsule collider (the
## playground's clicks and the flying slashes need something to hit). The sword is three meshes in
## the kit's shared prop shader (no StandardMaterial3D). Every figure gets the kit's blob shadow;
## nothing in the demos casts a real shadow since kit 15.

const PROPS := preload("res://demo/shared/demo_props.gd")

const CHEST: float = 1.3

static var _blade_mat: ShaderMaterial
static var _guard_mat: ShaderMaterial
static var _grip_mat: ShaderMaterial


## A training dummy with a collider. Returns its root; meta "chest" = chest height.
static func dummy(stage: Node, parent: Node3D, pos: Vector3, yaw: float = 0.0) -> Node3D:
	var root: StaticBody3D = StaticBody3D.new()
	root.name = "Dummy"
	root.position = pos
	root.rotation.y = yaw
	parent.add_child(root)
	stage.call(&"mannequin", Vector3.ZERO, root, 0.0)
	var col: CollisionShape3D = CollisionShape3D.new()
	var cs: CapsuleShape3D = CapsuleShape3D.new()
	cs.radius = 0.34
	cs.height = 1.8
	col.shape = cs
	col.position.y = 0.9
	root.add_child(col)
	root.set_meta("chest", CHEST)
	return root


## The chest of a dummy, in world space.
static func chest(d: Node3D) -> Vector3:
	return d.global_position + Vector3(0.0, CHEST * d.scale.y, 0.0)


## A sword whose blade points along +Y from the pivot. Returns the pivot (rotate it to swing).
static func sword(stage: Node, parent: Node3D, pos: Vector3, length: float = 1.15) -> Node3D:
	if _blade_mat == null:
		_blade_mat = PROPS.metal_material(Color(0.7, 0.73, 0.78), 0.3, 0.85)
		_guard_mat = PROPS.metal_material(Color(0.55, 0.46, 0.28), 0.4, 0.8)
		_grip_mat = PROPS.kit_material(&"wood_dark")
	var pivot: Node3D = Node3D.new()
	pivot.name = "Sword"
	pivot.position = pos
	parent.add_child(pivot)
	var bb: BoxMesh = BoxMesh.new()
	bb.size = Vector3(0.07, length, 0.018)
	_part(pivot, bb, _blade_mat, Vector3(0.0, 0.22 + length * 0.5, 0.0))
	var gb: BoxMesh = BoxMesh.new()
	gb.size = Vector3(0.32, 0.05, 0.06)
	_part(pivot, gb, _guard_mat, Vector3(0.0, 0.2, 0.0))
	var gc: CylinderMesh = CylinderMesh.new()
	gc.top_radius = 0.025
	gc.bottom_radius = 0.025
	gc.height = 0.22
	gc.radial_segments = 12
	_part(pivot, gc, _grip_mat, Vector3(0.0, 0.08, 0.0))
	stage.call(&"adopt", pivot)
	return pivot


static func _part(pivot: Node3D, m: Mesh, mat: Material, at: Vector3) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position = at
	pivot.add_child(mi)


## EDGEFLUX's glow on the studio (the old arena's: intensity 0.7, bloom 0.05, threshold 0.9, additive).
static func glow_levels(stage: Node) -> void:
	var env: Environment = stage.get("environment")
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 0.9
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
