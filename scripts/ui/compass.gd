class_name Compass
extends Control
## Top-of-screen compass strip: cardinal points, found landmarks, and faint hints of nearby undiscovered things.

const FOV := 180.0 ## degrees shown across the strip
const HINT_NEAR := 60.0
const HINT_FAR := 200.0
const CARDINALS := [[0.0, "北"], [90.0, "東"], [180.0, "南"], [-90.0, "西"]]

var player: Player
var camera_rig: FollowCamera
var discoveries: DiscoveryWorld

## Degrees from the camera's forward direction to `to` (right is positive), in [-180, 180].
## cam_yaw uses Godot's rotation.y convention (0 = facing -Z / north).
static func bearing_offset(cam_yaw: float, from: Vector3, to: Vector3) -> float:
	var d := to - from
	var target_yaw := atan2(-d.x, -d.z)
	return wrapf(rad_to_deg(cam_yaw - target_yaw), -180.0, 180.0)

## How strongly an undiscovered thing at `dist` meters shows on the compass.
static func hint_strength(dist: float) -> float:
	return clampf(1.0 - (dist - HINT_NEAR) / (HINT_FAR - HINT_NEAR), 0.0, 1.0)

func _process(_delta: float) -> void:
	queue_redraw()

func _x_for(offset_deg: float) -> float:
	return size.x * 0.5 + offset_deg / (FOV * 0.5) * size.x * 0.5

func _draw() -> void:
	if player == null or camera_rig == null:
		return
	var font := get_theme_default_font()
	var w := size.x
	var h := size.y
	draw_rect(Rect2(0, 0, w, h), Color(0, 0, 0, 0.35))
	var yaw := camera_rig.yaw
	# ticks every 15 degrees
	for i in 24:
		var heading := i * 15.0
		var off := wrapf(rad_to_deg(yaw) + heading, -180.0, 180.0)
		if absf(off) > FOV * 0.5:
			continue
		var x := _x_for(off)
		var major := i % 6 == 0
		draw_line(Vector2(x, h - (12 if major else 6)), Vector2(x, h), Color(1, 1, 1, 0.6), 1.0)
	for c in CARDINALS:
		var off := wrapf(rad_to_deg(yaw) + c[0], -180.0, 180.0)
		if absf(off) <= FOV * 0.5:
			var x := _x_for(off)
			draw_string(font, Vector2(x - 9, h - 14), c[1], HORIZONTAL_ALIGNMENT_CENTER, -1, 18, Color(1, 0.95, 0.8) if c[1] == "北" else Color(1, 1, 1, 0.85))
	if discoveries == null:
		return
	var pos := player.global_position
	for d in discoveries.discoverables():
		var found := Discovery.is_discovered(d.def.id)
		var landmark: bool = d.radius > Discoverable.RADIUS
		var off := bearing_offset(yaw, pos, d.world_pos)
		if absf(off) > FOV * 0.5:
			continue
		var x := _x_for(off)
		if found and landmark:
			var s := 7.0
			var pts := PackedVector2Array([Vector2(x, h * 0.5 - s), Vector2(x + s, h * 0.5), Vector2(x, h * 0.5 + s), Vector2(x - s, h * 0.5)])
			draw_colored_polygon(pts, Color(1.0, 0.85, 0.45))
		elif not found:
			var k := hint_strength(Vector2(pos.x - d.world_pos.x, pos.z - d.world_pos.z).length())
			if k > 0.0:
				for r in [9.0, 6.0, 3.0]:
					draw_circle(Vector2(x, h * 0.5), r, Color(1.0, 0.95, 0.6, 0.22 * k * (12.0 - r) / 3.0))
