class_name VulnaluxBurstSlots
extends RefCounted
## A ring of burst slots for the batched layers of VulnaluxImpact3D: each slot is three vec4s (a, b, c) that the layer's shader reads as
## s_a[k], s_b[k], s_c[k]; a new burst takes the oldest slot, so a node fires again before its
## last burst is over and never allocates after it is built.
## By convention a.w is the burst's start second (on the node's clock); an empty slot starts
## a million seconds ago.

const EMPTY_T: float = -1.0e6

var a: PackedVector4Array = PackedVector4Array()
var b: PackedVector4Array = PackedVector4Array()
var c: PackedVector4Array = PackedVector4Array()
var size: int = 0
var _next: int = 0


func _init(slot_count: int) -> void:
	size = clampi(slot_count, 1, 8)
	# The shaders declare 8: the arrays always carry 8 so a short array never reaches them.
	a.resize(8)
	b.resize(8)
	c.resize(8)
	clear()


## Takes the oldest slot for a burst; returns its index.
func put(va: Vector4, vb: Vector4, vc: Vector4) -> int:
	var k: int = _next % size
	_next += 1
	a[k] = va
	b[k] = vb
	c[k] = vc
	return k


## The slot most recently taken (-1 before the first).
func last() -> int:
	return -1 if _next == 0 else (_next - 1) % size


func clear() -> void:
	for k in 8:
		a[k] = Vector4(0.0, -1000.0, 0.0, EMPTY_T)
		b[k] = Vector4()
		c[k] = Vector4()
	_next = 0


## Slots whose burst started no more than `seconds` before `now`. The start is kept in a
## 32-bit vec4, so a burst from this very frame can read a hair in the future: allow 1 ms.
func live(now: float, seconds: float) -> int:
	var n: int = 0
	for k in size:
		var age: float = now - a[k].w
		if age > -0.001 and age < seconds:
			n += 1
	return n


func push(mat: ShaderMaterial, with_c: bool = true) -> void:
	if mat == null:
		return
	mat.set_shader_parameter("s_a", a)
	mat.set_shader_parameter("s_b", b)
	if with_c:
		mat.set_shader_parameter("s_c", c)
	mat.set_shader_parameter("slots", size)
