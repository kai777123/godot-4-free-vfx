class_name VulnaluxMeshes
extends RefCounted
## Meshes built in code (no imported mesh anywhere in the pack). Static functions only.
## Particle batches are quads whose CUSTOM0.x carries the particle index; the shaders read the
## per-particle start from uniform arrays (vulnalux_drop.gdshader), so one mesh serves any
## burst. No CUSTOM3 and no TANGENT anywhere. The free pack has the quad and the particle
## batch; the full pack adds the blade, the swing arcs and the club.


## A flat quad in the XY plane facing +Z, centred.
static func quad(size: Vector2) -> ArrayMesh:
	var h: Vector2 = size * 0.5
	var v: PackedVector3Array = PackedVector3Array([Vector3(-h.x, -h.y, 0.0), Vector3(h.x, -h.y, 0.0), Vector3(h.x, h.y, 0.0), Vector3(-h.x, h.y, 0.0)])
	var n: PackedVector3Array = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
	var uv: PackedVector2Array = PackedVector2Array([Vector2(0.0, 1.0), Vector2(1.0, 1.0), Vector2(1.0, 0.0), Vector2(0.0, 0.0)])
	return _build(v, n, uv, PackedInt32Array([0, 2, 1, 0, 3, 2]), PackedFloat32Array())


## `count` quads stacked at the origin. Per vertex: UV = corner (0..1), CUSTOM0 = (index,
## rand, rand, rand). The vertex shader moves every corner itself.
static func batch(count: int, seed: int) -> ArrayMesh:
	var v: PackedVector3Array = PackedVector3Array()
	var n: PackedVector3Array = PackedVector3Array()
	var uv: PackedVector2Array = PackedVector2Array()
	var c0: PackedFloat32Array = PackedFloat32Array()
	var idx: PackedInt32Array = PackedInt32Array()
	var corners: Array[Vector2] = [Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)]
	for i in count:
		var r1: float = _hash11(float(i) * 1.37 + float(seed) * 0.173)
		var r2: float = _hash11(float(i) * 2.11 + float(seed) * 0.311 + 5.0)
		var r3: float = _hash11(float(i) * 3.07 + float(seed) * 0.517 + 9.0)
		var base: int = v.size()
		for c: Vector2 in corners:
			v.append(Vector3(c.x - 0.5, c.y - 0.5, 0.0) * 0.01)
			n.append(Vector3.UP)
			uv.append(c)
			c0.append_array(PackedFloat32Array([float(i), r1, r2, r3]))
		idx.append_array(PackedInt32Array([base, base + 1, base + 2, base, base + 2, base + 3]))
	return _build(v, n, uv, idx, c0)


static func _build(verts: PackedVector3Array, normals: PackedVector3Array, uvs: PackedVector2Array, idx: PackedInt32Array, custom0: PackedFloat32Array) -> ArrayMesh:
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = normals
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	var flags: int = 0
	if not custom0.is_empty():
		arr[Mesh.ARRAY_CUSTOM0] = custom0
		flags = Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	var m: ArrayMesh = ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, flags)
	return m


static func _hash11(x: float) -> float:
	var s: float = sin(x * 127.1 + 311.7) * 43758.5453
	return s - floorf(s)
