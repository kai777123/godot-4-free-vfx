class_name CineluxMeshes
extends RefCounted
## Shared mesh generators and mesh processing for CINELUX effects.
##
## Attributes for free elements (quads, strips):
##   VERTEX.x = element index, UV = corner / (side, along), TANGENT.xyz = face normal
## Lite version: quads() and strips() only (the bolt's ember quads and tail strips).

static var _cache: Dictionary = {}


# ---------------------------------------------------------------- free elements

static func quads(count: int) -> ArrayMesh:
	return _strip_mesh("q3_%d" % count, count, 1, false)


static func strips(count: int, segments: int) -> ArrayMesh:
	return _strip_mesh("s3_%d_%d" % [count, segments], count, segments, false)


# ---------------------------------------------------------------- mesh maths

static func clear_cache() -> void:
	_cache.clear()


# ---------------------------------------------------------------- internals

static func _cached_mesh(key: String, src: Mesh) -> ArrayMesh:
	if not _cache.has(key):
		return null
	var entry: Array = _cache[key]
	var wr: WeakRef = entry[0]
	if wr == null or wr.get_ref() == src:
		return entry[1]
	_cache.erase(key)
	return null


static func _strip_mesh(key: String, count: int, segments: int, flat: bool) -> ArrayMesh:
	var hit: ArrayMesh = _cached_mesh(key, null)
	if hit:
		return hit
	count = maxi(count, 1)
	var per: int = (segments + 1) * 2
	var n: int = count * per
	var uvs: PackedVector2Array = PackedVector2Array()
	uvs.resize(n)
	var idx: PackedInt32Array = PackedInt32Array()
	idx.resize(count * segments * 6)
	var v3: PackedVector3Array = PackedVector3Array()
	var v2: PackedVector2Array = PackedVector2Array()
	if flat:
		v2.resize(n)
	else:
		v3.resize(n)
	var k: int = 0
	for i: int in count:
		var b: int = i * per
		var fi: float = float(i)
		for s: int in segments + 1:
			var along: float = float(s) / float(segments)
			var j: int = b + s * 2
			uvs[j] = Vector2(0.0, along)
			uvs[j + 1] = Vector2(1.0, along)
			if flat:
				v2[j] = Vector2(fi, 0.0)
				v2[j + 1] = Vector2(fi, 1.0)
			else:
				v3[j] = Vector3(fi, 0.0, 0.0)
				v3[j + 1] = Vector3(fi, 1.0, 0.0)
		for s: int in segments:
			var j: int = b + s * 2
			idx[k] = j
			idx[k + 1] = j + 1
			idx[k + 2] = j + 3
			idx[k + 3] = j
			idx[k + 4] = j + 3
			idx[k + 5] = j + 2
			k += 6
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	if flat:
		arrays[Mesh.ARRAY_VERTEX] = v2
	else:
		arrays[Mesh.ARRAY_VERTEX] = v3
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_cache[key] = [null, mesh]
	return mesh


class _Builder extends RefCounted:
	var v: PackedVector3Array = PackedVector3Array()
	var n: PackedVector3Array = PackedVector3Array()
	var t: PackedFloat32Array = PackedFloat32Array()
	var uv: PackedVector2Array = PackedVector2Array()
	var uv2: PackedVector2Array = PackedVector2Array()
	var col: PackedColorArray = PackedColorArray()
	var idx: PackedInt32Array = PackedInt32Array()
	var bones: PackedInt32Array = PackedInt32Array()
	var weights: PackedFloat32Array = PackedFloat32Array()

	func build() -> ArrayMesh:
		var mesh: ArrayMesh = ArrayMesh.new()
		if v.is_empty():
			return mesh
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = v
		arrays[Mesh.ARRAY_NORMAL] = n
		arrays[Mesh.ARRAY_TANGENT] = t
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_TEX_UV2] = uv2
		arrays[Mesh.ARRAY_COLOR] = col
		arrays[Mesh.ARRAY_INDEX] = idx
		if bones.size() == v.size() * 4 and weights.size() == bones.size():
			arrays[Mesh.ARRAY_BONES] = bones
			arrays[Mesh.ARRAY_WEIGHTS] = weights
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return mesh
