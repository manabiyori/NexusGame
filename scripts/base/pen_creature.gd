class_name PenCreature
extends Node3D
## A kept creature walking about inside its pen (4-3). Not a monster: not in the "monster"
## group, no collision, not hit by attacks, not on the map. Uses the monster's looks.
## Stops and hides when the player is far (BaseData.PEN_VIEW).

const SPEED := 0.8
const INSIDE := 2.3 ## m from the pen centre it may wander (the pen is 6×6 m)

var id := 0
var species: StringName
var pen_center := Vector3.ZERO
var gen: TerrainGen
var _vis: Dictionary
var _target := Vector3.ZERO
var _wait := 0.0
var _t := 0.0
var _name: Label3D
var pat: Interactable

static func create(rec: Dictionary, center: Vector3, p_gen: TerrainGen, on_pet: Callable) -> PenCreature:
	var c := PenCreature.new()
	c.id = rec["id"]
	c.species = rec["sp"]
	c.pen_center = center
	c.gen = p_gen
	var t: Dictionary = rec.get("traits", {}) if rec.get("traits") is Dictionary else {}
	c._vis = MonsterVisuals.build(rec["sp"], rec["tier"], EcoRules.look(t)) # 4-4: as it looked in the wild
	c.add_child(c._vis["root"])
	var k := 0.85 * clampf(float(t.get("scale", 1.0)), 0.7, 1.7)
	c._vis["root"].scale = Vector3.ONE * k
	c._vis["height"] *= k / 0.85
	c.pat = Interactable.make("なでる", 1.8, on_pet.bind(rec["id"]))
	c.add_child(c.pat)
	c._name = Label3D.new()
	c._name.font = UiFont.get_font()
	c._name.font_size = 44
	c._name.pixel_size = 0.005
	c._name.outline_size = 8
	c._name.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	c._name.position.y = c._vis["height"] + 0.35
	c._name.modulate = Color(1.0, 0.95, 0.85)
	c.add_child(c._name)
	return c

func _ready() -> void:
	_t = randf() * 10.0
	position = _pick()
	_target = _pick()
	for l in find_children("*", "OmniLight3D", true, false):
		(l as OmniLight3D).shadow_enabled = false

## Name over the head; a ★ for a rare one once 見分ける目 is known.
func set_label(text: String) -> void:
	_name.text = text

func _pick() -> Vector3:
	for i in 8:
		var p := pen_center + Vector3(randf_range(-INSIDE, INSIDE), 0, randf_range(-INSIDE, INSIDE))
		var local := p - pen_center
		if local.x < -1.0 and local.z < -1.0: # the shelter corner: only sometimes
			if randf() < 0.7:
				continue
		return _on_ground(p)
	return _on_ground(pen_center)

func _on_ground(p: Vector3) -> Vector3:
	p.y = gen.height_at(p.x, p.z) if gen else pen_center.y
	return p

func _physics_process(delta: float) -> void:
	_t += delta
	var d := _target - position
	d.y = 0.0
	var moving := false
	if _wait > 0.0:
		_wait -= delta
	elif d.length() < 0.2:
		_wait = randf_range(1.5, 4.0)
		_target = _pick()
	else:
		var step := d.normalized() * minf(SPEED * delta, d.length())
		position = _on_ground(position + step)
		rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.z), clampf(delta * 5.0, 0.0, 1.0))
		moving = true
	var body: Node3D = _vis["parts"]["body"]
	match species:
		&"mossling":
			body.position.y = absf(sin(_t * (6.0 if moving else 2.0))) * (0.15 if moving else 0.04)
		&"duskwing":
			body.position.y = 1.1 + sin(_t * 2.2) * 0.2
			var flap := sin(_t * 10.0) * 0.6
			(_vis["parts"]["wing_l"] as Node3D).rotation.z = flap
			(_vis["parts"]["wing_r"] as Node3D).rotation.z = -flap
		&"wisp":
			body.position.y = 0.9 + sin(_t * 1.8) * 0.15
		&"evemoth":
			body.position.y = 1.2 + sin(_t * 1.7) * 0.2
			var beat := sin(_t * 24.0) * 0.8
			(_vis["parts"]["wing_l"] as Node3D).rotation.z = beat
			(_vis["parts"]["wing_r"] as Node3D).rotation.z = -beat
		&"sporelamp":
			body.rotation.z = sin(_t * 1.3) * 0.08
		_:
			body.position.y = absf(sin(_t * 5.0)) * (0.05 if moving else 0.0)

## Hearts when patted.
func hearts() -> void:
	Burst.spawn(get_parent(), global_position + Vector3.UP * (_vis["height"] + 0.2), Color(1.0, 0.5, 0.65), 14)
