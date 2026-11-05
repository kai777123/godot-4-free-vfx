class_name TerraluxDemoRocks
extends RefCounted
## Demo only: rocks built in code, for the scale props of the shared stage and for the
## rock fist that hits the floor in the hero shots. No texture, no imported mesh.
##
##   var mat := TerraluxDemoRocks.material(pal)        # one material for every rock
##   TerraluxDemoRocks.cluster(parent, Vector3(-5.1, 0.0, 1.4), 0.56, 4, 7, mat)
##
## A rock is an icosahedron subdivided once (80 faces), stretched to its own size,
## warped by smooth noise on its vertices and cut flat underneath, then flat shaded, so it
## reads as a chamfered polyhedron with lumps and not as a sphere. The colouring is the
## shard shader's three faces (the review of 2026-10-12, item 10): a lit, dusty top, darker
## sides that only brighten where the sun reaches them, and a dark underside - so the props
## are made the same way the rock the pack throws up is.
##
## Meshes are cached by (seed, size class) and shared.

const ROCK_SHADER: Shader = preload("res://demo/shared/demo_rock.gdshader")

static var _cache: Dictionary = {}


## A rock mesh of `size` metres (x = width, y = height, z = depth) for `seed_value`.
static func mesh(size: Vector3, seed_value: int) -> ArrayMesh:
	var key: String = "%d_%.2f_%.2f_%.2f" % [seed_value, size.x, size.y, size.z]
	if _cache.has(key):
		return _cache[key]
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var verts: PackedVector3Array = PackedVector3Array()
	var tris: PackedInt32Array = PackedInt32Array()
	_icosphere(verts, tris)
	# Three smooth sine lumps at different frequencies and phases: smooth, so neighbouring
	# faces keep their shared vertex and the surface stays closed; low frequency, so the
	# result is a few big lumps and a chamfered outline rather than noise.
	var ph: Array[float] = []
	for _i: int in 6:
		ph.append(rng.randf_range(0.0, TAU))
	var fq: Vector3 = Vector3(rng.randf_range(2.2, 3.4), rng.randf_range(2.0, 3.2),
		rng.randf_range(2.4, 3.6))
	var amp: float = rng.randf_range(0.10, 0.17)
	# Cut flat underneath: a rock that sits on the ground has a base, and a sphere resting
	# on one point has nothing for the contact shadow to hang off.
	var cut: float = rng.randf_range(-0.52, -0.36)
	var warped: PackedVector3Array = PackedVector3Array()
	for v: Vector3 in verts:
		var n: Vector3 = v.normalized()
		var lump: float = 1.0 \
			+ amp * sin(n.x * fq.x + ph[0]) * cos(n.y * fq.y + ph[1]) \
			+ amp * 0.8 * sin(n.z * fq.z + ph[2]) * sin(n.x * fq.y + ph[3]) \
			+ amp * 0.5 * cos(n.y * fq.x * 1.7 + ph[4]) * cos(n.z * fq.y * 1.3 + ph[5])
		var p: Vector3 = n * lump
		p.y = maxf(p.y, cut)
		# The base lands on y = 0 and the top near size.y.
		warped.append(Vector3(p.x * size.x * 0.5, (p.y - cut) / (1.0 - cut) * size.y,
			p.z * size.z * 0.5))
	# Flat shading: every face gets its own three vertices and its own normal, which is
	# what turns the lumps into facets. UV2.y carries the face kind the shard shader uses
	# (0 top, 1 side, 2 underside) so a demo rock can be coloured the same way.
	var out_v: PackedVector3Array = PackedVector3Array()
	var out_n: PackedVector3Array = PackedVector3Array()
	var out_uv: PackedVector2Array = PackedVector2Array()
	var out_uv2: PackedVector2Array = PackedVector2Array()
	var out_i: PackedInt32Array = PackedInt32Array()
	var k: int = 0
	while k + 2 < tris.size():
		var a: Vector3 = warped[tris[k]]
		var b: Vector3 = warped[tris[k + 1]]
		var c: Vector3 = warped[tris[k + 2]]
		var nrm: Vector3 = (b - a).cross(c - a)
		if nrm.length_squared() < 0.0000001:
			k += 3
			continue
		nrm = nrm.normalized()
		var kind: float = 1.0
		if nrm.y > 0.55:
			kind = 0.0
		elif nrm.y < -0.55:
			kind = 2.0
		var base: int = out_v.size()
		# The icosahedron's faces run anticlockwise seen from outside (the usual GL
		# order) and `nrm` points out. Godot's front face is clockwise, so the corners go
		# in as a, c, b: up to 1.0 they went in as a, b, c and cull_back drew the rock
		# inside out (1.0.1, the Reddit report of 2026-10-15).
		for p: Vector3 in [a, c, b]:
			out_v.append(p)
			out_n.append(nrm)
			out_uv.append(Vector2(p.x, p.z))
			out_uv2.append(Vector2(0.0, kind))
		out_i.append(base)
		out_i.append(base + 1)
		out_i.append(base + 2)
		k += 3
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = out_v
	arrays[Mesh.ARRAY_NORMAL] = out_n
	arrays[Mesh.ARRAY_TEX_UV] = out_uv
	arrays[Mesh.ARRAY_TEX_UV2] = out_uv2
	arrays[Mesh.ARRAY_INDEX] = out_i
	var m: ArrayMesh = ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_cache[key] = m
	return m


## One shared material for the rocks of a stage, coloured from the stage palette: the
## warm debris colour the pack digs up (carry-over 34 - a neutral grey box under this
## stage's cool rim light and cool sky reads as blue plastic), the floor's own colour on
## the dusty top, and a dark underside.
static func material(pal: Dictionary, darken: float = 1.0) -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = ROCK_SHADER
	recolour(mat, pal, darken)
	return mat


static func recolour(mat: ShaderMaterial, pal: Dictionary, darken: float = 1.0) -> void:
	var debris: Color = Color.WHITE
	debris = pal["debris"]
	var ground: Color = Color.WHITE
	ground = pal["ground"]
	var lip: Color = Color.WHITE
	lip = pal["lip"]
	var rock: Color = Color(debris.r, debris.g, debris.b) * 1.5 * darken
	var top: Color = rock.lerp(Color(ground.r, ground.g, ground.b) * 2.4, 0.45)
	mat.set_shader_parameter("side_color", rock)
	mat.set_shader_parameter("top_color", top)
	mat.set_shader_parameter("under_color", rock * 0.35)
	mat.set_shader_parameter("lip_color", Color(lip.r, lip.g, lip.b))


## One rock of `size` at `at` (the point on the floor under its middle), turned by `yaw`.
static func rock(parent: Node3D, at: Vector3, size: Vector3, yaw: float,
		seed_value: int, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh(size, seed_value)
	mi.material_override = mat
	# Sunk a little, so the cut base is under the floor and no sliver of light shows.
	mi.position = at + Vector3(0.0, -0.02, 0.0)
	mi.rotation.y = yaw
	parent.add_child(mi)
	return mi


## A cluster of `count` rocks huddled round `at`: one big one of about `big` metres and
## the rest smaller, leaning against it. 3 to 5 is what a pile of stones at the edge of a
## yard looks like; one box on its own is what the review of 2026-10-12 asked to be
## replaced.
static func cluster(parent: Node3D, at: Vector3, big: float, count: int, seed_value: int,
		mat: Material) -> Node3D:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value * 31 + 7
	var group: Node3D = Node3D.new()
	group.position = at
	parent.add_child(group)
	var n: int = clampi(count, 1, 8)
	var main_size: Vector3 = Vector3(big * rng.randf_range(0.95, 1.25),
		big * rng.randf_range(0.70, 0.95), big * rng.randf_range(0.85, 1.1))
	rock(group, Vector3.ZERO, main_size, rng.randf_range(0.0, TAU), seed_value, mat)
	for i: int in n - 1:
		var s: float = big * rng.randf_range(0.30, 0.58)
		var ang: float = rng.randf_range(0.0, TAU)
		var d: float = main_size.x * 0.5 + s * rng.randf_range(0.25, 0.55)
		var sz: Vector3 = Vector3(s * rng.randf_range(0.9, 1.3), s * rng.randf_range(0.6, 0.95),
			s * rng.randf_range(0.85, 1.2))
		rock(group, Vector3(cos(ang) * d, 0.0, sin(ang) * d), sz, rng.randf_range(0.0, TAU),
			seed_value + 101 + i, mat)
	return group


## An icosahedron subdivided once: 42 vertices, 80 faces, radius 1.
static func _icosphere(verts: PackedVector3Array, tris: PackedInt32Array) -> void:
	var t: float = (1.0 + sqrt(5.0)) * 0.5
	var base: Array[Vector3] = [
		Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
		Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
		Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1),
	]
	for v: Vector3 in base:
		verts.append(v.normalized())
	var faces: Array = [
		[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11],
		[1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
		[3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9],
		[4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1],
	]
	var mids: Dictionary = {}
	for f: Array in faces:
		var a: int = f[0]
		var b: int = f[1]
		var c: int = f[2]
		var ab: int = _mid(verts, mids, a, b)
		var bc: int = _mid(verts, mids, b, c)
		var ca: int = _mid(verts, mids, c, a)
		var quads: PackedInt32Array = PackedInt32Array([a, ab, ca, b, bc, ab, c, ca, bc,
			ab, bc, ca])
		tris.append_array(quads)


static func _mid(verts: PackedVector3Array, mids: Dictionary, a: int, b: int) -> int:
	var key: int = mini(a, b) * 1000 + maxi(a, b)
	if mids.has(key):
		return mids[key]
	var p: Vector3 = ((verts[a] + verts[b]) * 0.5).normalized()
	verts.append(p)
	mids[key] = verts.size() - 1
	return verts.size() - 1
