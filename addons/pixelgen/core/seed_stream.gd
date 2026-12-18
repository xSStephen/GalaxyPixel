@tool
class_name PixelGenSeedStream
extends RefCounted
## Deterministic random numbers keyed by name.
##
##     var s := PixelGenSeedStream.new(params.random_seed)
##     var cover := s.derive("Cloud/cloud_cover").range_f(0.35, 0.6)
##
## derive(key) gives an independent child stream, so adding a new random value
## under a new key never changes the values that already exist, and nothing
## depends on call order or on Godot's global random generator.
## Only 32-bit integer math is used (no engine RNG), so the numbers are the same
## on every platform and every Godot version. tools/unit_tests.gd pins them.

const MASK := 0xFFFFFFFF

var _state := 0
var _counter := 0


func _init(random_seed: int = 0, key: String = "") -> void:
	_state = _mix(_mix(random_seed & MASK) ^ _mix(((random_seed >> 32) & MASK) ^ 0x9E3779B9))
	if not key.is_empty():
		_state = _hash_key(_state, key)


## An independent stream for `key`. Same parent + same key = same stream.
func derive(key: String) -> PixelGenSeedStream:
	var child := PixelGenSeedStream.new()
	child._state = _hash_key(_state, key)
	return child


## Next value in [0, 2^32).
func next_u32() -> int:
	_counter += 1
	return _mix(_state ^ _mix(_counter))


## Next value in [0, 1).
func next_float() -> float:
	return next_u32() / 4294967296.0


func range_f(from: float, to: float) -> float:
	return from + (to - from) * next_float()


## Integer in [from, to], both included.
func range_i(from: int, to: int) -> int:
	return from + next_u32() % (to - from + 1)


## 32-bit integer hash ("lowbias32" by Chris Wellons).
static func _mix(x: int) -> int:
	x &= MASK
	x ^= x >> 16
	x = _mul32(x, 0x7FEB352D)
	x ^= x >> 15
	x = _mul32(x, 0x846CA68B)
	x ^= x >> 16
	return x


## (a * b) mod 2^32 without overflowing 64-bit ints.
static func _mul32(a: int, b: int) -> int:
	return ((a * (b & 0xFFFF)) + (((a * (b >> 16)) & 0xFFFF) << 16)) & MASK


static func _hash_key(state: int, key: String) -> int:
	var h := _mix(state ^ 0x5BD1E995)
	for byte in key.to_utf8_buffer():
		h = _mix(h ^ byte)
	return h
