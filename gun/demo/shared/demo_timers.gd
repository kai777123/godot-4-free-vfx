class_name MuzzluxDemoTimers
extends Node
## Demo only: the little scheduler every demo scene runs on. A slot says "fire this gun every
## 0.4 s, drop a casing 2 s from now, stop in 6 s", and when the slot changes every one of those
## is dropped in one call - which is what keeps the showcase from firing a gun that was freed
## two slots ago.
##
##   timers.every(0.4, 0.1, gun.fire)      # repeating, first call after 0.1 s
##   timers.later(2.0, func() -> void: ...)  # one shot
##   timers.clear()                        # the slot changed

class Entry:
	var every: float = -1.0
	var left: float = 0.0
	var fn: Callable


var _entries: Array[Entry] = []
## Set while the start panel is up, so a slot does not run through its whole cycle unseen.
var paused: bool = false


func every(seconds: float, first: float, fn: Callable) -> void:
	var e: Entry = Entry.new()
	e.every = maxf(seconds, 0.016)
	e.left = first
	e.fn = fn
	_entries.append(e)


func later(seconds: float, fn: Callable) -> void:
	var e: Entry = Entry.new()
	e.left = seconds
	e.fn = fn
	_entries.append(e)


func clear() -> void:
	_entries.clear()


func count() -> int:
	return _entries.size()


func _process(delta: float) -> void:
	if paused or _entries.is_empty():
		return
	var i: int = 0
	while i < _entries.size():
		var e: Entry = _entries[i]
		e.left -= delta
		if e.left > 0.0:
			i += 1
			continue
		if e.every < 0.0:
			_entries.remove_at(i)
		else:
			e.left += e.every
			i += 1
		if e.fn.is_valid():
			e.fn.call()
