extends RefCounted
## GLACILUX's targets for the studio stage (shared demo kit 15, LOOK_STUDIO). Demo only.
##
## The ice effect covers ONE MeshInstance3D, so every target here is a single mesh in the
## kit's shared prop shader (no StandardMaterial3D): a crate and a barrel, and the "statue" =
## the kit's smooth mannequin in warm stone on one of the kit's pedestals (the pedestal is a
## separate prop and stays dry; the ice sits on the figure). Warm bodies on purpose: a cold
## blue shell only reads on something warm. Every target gets the kit's blob shadow (no real
## shadows in the demos since kit 15).

const PROPS := preload("res://demo/shared/demo_props.gd")
const FIGURE := preload("res://demo/shared/demo_figure.gd")

const WOOD: Color = Color(0.5, 0.34, 0.2)
const BARREL_RED: Color = Color(0.56, 0.2, 0.14)
const STONE: Color = Color(0.58, 0.53, 0.46)

static var _crate_mats: Dictionary = {}
static var _barrel_mat: ShaderMaterial
static var _stone_mat: ShaderMaterial


static func crate(stage: Node, at: Vector3, size: float = 1.0, parent: Node3D = null) -> MeshInstance3D:
	var key: String = "%.2f" % size
	var m: ShaderMaterial = _crate_mats.get(key)
	if m == null:
		m = PROPS.material(WOOD, 1.1, 0.1, 1.0)
		_crate_mats[key] = m
	var b: BoxMesh = BoxMesh.new()
	b.size = Vector3.ONE * size
	b.subdivide_width = 3
	b.subdivide_height = 3
	b.subdivide_depth = 3
	var mi: MeshInstance3D = _put(stage, b, m, at + Vector3(0.0, size * 0.5, 0.0), parent)
	mi.name = "Crate"
	mi.rotation_degrees.y = fmod(at.x * 37.0, 30.0)
	_blob(mi, at, size * 0.5)
	return mi


static func barrel(stage: Node, at: Vector3, parent: Node3D = null) -> MeshInstance3D:
	if _barrel_mat == null:
		_barrel_mat = PROPS.material(BARREL_RED, 1.1, 0.1, 0.0)
	var c: CylinderMesh = CylinderMesh.new()
	c.top_radius = 0.38
	c.bottom_radius = 0.38
	c.height = 1.0
	c.radial_segments = 18
	c.rings = 3
	var mi: MeshInstance3D = _put(stage, c, _barrel_mat, at + Vector3(0.0, 0.5, 0.0), parent)
	mi.name = "Barrel"
	_blob(mi, at, 0.4)
	return mi


## The "stone statue": a warm stone mannequin standing on a pedestal. Returns the figure (the mesh
## to cover in ice; its origin is at its feet, so hit points are about y 0 to 1.8).
static func statue(stage: Node, at: Vector3, parent: Node3D = null) -> MeshInstance3D:
	var holder: Node3D = parent if parent != null else stage.get("props")
	if _stone_mat == null:
		_stone_mat = PROPS.flat_material(STONE, 0.7, 0.0, 0.05)
	var ped: Node3D = PROPS.pedestal(holder, at, 0.8, 0.5)
	stage.call(&"adopt", ped)
	var mi: MeshInstance3D = FIGURE.mannequin(holder, at + Vector3(0.0, 0.5, 0.0), deg_to_rad(20.0), _stone_mat)
	mi.name = "Statue"
	stage.call(&"adopt", mi)
	return mi


## A walking-figure-sized box collider for clicking (the playground's picks) on `mi`.
static func body(mi: MeshInstance3D) -> StaticBody3D:
	var sb: StaticBody3D = StaticBody3D.new()
	sb.name = "Body"
	var cs: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	var aabb: AABB = mi.mesh.get_aabb()
	box.size = aabb.size
	cs.shape = box
	cs.position = aabb.position + aabb.size * 0.5
	sb.add_child(cs)
	mi.add_child(sb)
	return sb


static func _put(stage: Node, m: Mesh, mat: Material, at: Vector3, parent: Node3D) -> MeshInstance3D:
	var mi: MeshInstance3D = stage.call(&"add_mesh", m, at, mat, Vector3.ZERO, parent)
	return mi


## The blob shadow of a target whose mesh centre is above `foot`: on the floor under it. A child
## of the mesh would be frozen with it, so the stage tracks it from beside.
static func _blob(mi: MeshInstance3D, foot: Vector3, radius: float) -> void:
	var holder: Node3D = mi.get_parent() as Node3D
	if holder == null:
		return
	var ground: Node3D = Node3D.new()
	ground.name = "Foot"
	holder.add_child(ground)
	ground.position = Vector3(foot.x, 0.0, foot.z)
	PROPS.blob_shadow(ground, radius)
	mi.set_meta(&"foot", ground)
