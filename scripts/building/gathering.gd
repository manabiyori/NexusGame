class_name Gathering
extends RefCounted
## Wood from trees and stone from rocks, by hitting them with the sword. Trees and rocks stay
## in the world; each gives YIELDS hits, then rests REGROW_SEC before giving again.

const REACH := 2.4 ## m from the player's feet to the trunk / rock edge
const TREE_R := 0.5
const ROCK_R := 1.2
const ARC_DOT := 0.25
const YIELDS := 4
const REGROW_SEC := 300.0

var _trees := PackedVector3Array()
var _rocks := PackedVector3Array()
var _used := {} ## "t12" / "r3" -> [hits used, time depleted]

func setup(trees: PackedVector3Array, rocks: PackedVector3Array) -> void:
	_trees = trees
	_rocks = rocks

## One sword swing at `pos` facing `fwd` (flat unit vector) at time `now` (s).
## Returns {} if nothing is in reach, {"depleted": true, "at": Vector3} if the nearest node rests,
## else {"item": &"wood"/&"stone", "count": int, "at": Vector3}.
func hit(pos: Vector3, fwd: Vector3, now: float) -> Dictionary:
	var best := ""
	var best_d := INF
	var best_p := Vector3.ZERO
	for pair in [["t", _trees, TREE_R], ["r", _rocks, ROCK_R]]:
		var pts: PackedVector3Array = pair[1]
		for i in pts.size():
			var d := Vector3(pts[i].x - pos.x, 0, pts[i].z - pos.z)
			var dist: float = d.length() - pair[2]
			if dist > REACH or dist >= best_d:
				continue
			if d.length() > 0.3 and fwd.dot(d.normalized()) < ARC_DOT:
				continue
			best = "%s%d" % [pair[0], i]
			best_d = dist
			best_p = pts[i]
	if best == "":
		return {}
	var u: Array = _used.get(best, [0, -INF])
	if u[0] >= YIELDS:
		if now - u[1] < REGROW_SEC:
			return {"depleted": true, "at": best_p}
		u = [0, -INF]
	u[0] += 1
	if u[0] >= YIELDS:
		u[1] = now
	_used[best] = u
	var tree := best.begins_with("t")
	return {"item": &"wood" if tree else &"stone", "count": 2 if tree else 1, "at": best_p}
