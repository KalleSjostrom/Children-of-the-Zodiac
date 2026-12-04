class_name JRandom
extends RefCounted
## java.util.Random API on top of RandomNumberGenerator.

var _rng := RandomNumberGenerator.new()
## Dev (the battle log, BattleLog.rng): this generator's draws, and every
## generator's, so far.
var draws := 0
static var all_draws := 0


## Without a seed: a random seed, or one derived from the deterministic seed
## (J.setDeterministic).
func _init(seed_value = null) -> void:
	if seed_value == null:
		if J.deterministic:
			_rng.seed = J.nextSeed()
		else:
			_rng.randomize()
	else:
		_rng.seed = int(seed_value)


func setSeed(seed_value: int) -> void:
	_rng.seed = seed_value


## nextInt() or nextInt(n) -> [0, n).
func nextInt(n: int = -1) -> int:
	draws += 1
	all_draws += 1
	if n <= 0:
		return _rng.randi() - 2147483648
	return _rng.randi() % n


func nextFloat() -> float:
	draws += 1
	all_draws += 1
	return _rng.randf()


func nextDouble() -> float:
	draws += 1
	all_draws += 1
	return _rng.randf()


func nextBoolean() -> bool:
	draws += 1
	all_draws += 1
	return _rng.randi() % 2 == 0


func nextGaussian() -> float:
	draws += 1
	all_draws += 1
	return _rng.randfn(0.0, 1.0)
