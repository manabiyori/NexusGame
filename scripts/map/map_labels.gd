class_name MapLabels
## Keeps names on the big map from sitting on top of each other: each name tries its own spot,
## then a little lower / higher / to the left of its mark; a name with no free spot near its mark is
## left out (null) - its mark is still drawn.

const STEP := 4.0 ## px kept between names

## items: [[top-left wanted, size], ...] in priority order. Returns the top-left to use, or null.
## blocked: rects (other marks' icons) names should not cover.
static func place(items: Array, blocked: Array = []) -> Array:
	var taken: Array[Rect2] = []
	taken.assign(blocked)
	var out := []
	for it in items:
		var at: Vector2 = it[0]
		var size: Vector2 = it[1]
		var dy := size.y + STEP
		var tries := [at, at + Vector2(0, dy), at - Vector2(0, dy), at + Vector2(0, dy * 2.0),
			at - Vector2(0, dy * 2.0), at - Vector2(size.x + 24.0, 0), at - Vector2(size.x + 24.0, -dy)]
		var got = null
		for p in tries:
			var r := Rect2(p, size)
			if not taken.any(func(t: Rect2): return t.grow(STEP * 0.5).intersects(r)):
				got = p
				taken.append(r)
				break
		out.append(got)
	return out
