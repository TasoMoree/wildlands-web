extends RefCounted
class_name BuildRules

static func sort_scores(entries: Array) -> Array:
	var result := entries.duplicate(true)
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var score_a := int(a.get("score", 0))
		var score_b := int(b.get("score", 0))
		if score_a == score_b:
			return str(a.get("name", "")) < str(b.get("name", ""))
		return score_a > score_b
	)
	return result

static func reward_for_rank(rank: int) -> int:
	match rank:
		1:
			return 60
		2:
			return 35
		3:
			return 20
		4:
			return 10
		_:
			return 0

static func block_points(is_golden: bool) -> int:
	return 3 if is_golden else 1

static func seconds_to_clock(seconds: float) -> String:
	var safe_seconds := maxi(0, int(ceil(seconds)))
	return "%02d:%02d" % [int(safe_seconds / 60), safe_seconds % 60]
