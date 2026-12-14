class_name RideLegs
extends SkeletonModifier3D
## Turns the seated "Driving" pose into a riding seat: after the animation, swings each
## thigh down and out so the legs straddle the horse instead of sitting on a chair.

const LOWER := deg_to_rad(42.0) ## knees down
const SPREAD := deg_to_rad(24.0) ## knees apart
var hero: Node3D ## the HeroModel: its space is the one the angles are given in

const SHIN_BACK := deg_to_rad(-18.0) ## heels back under the hips, toward the stirrups

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	# work in the hero's own space (faces +Z, Y up), whatever the skeleton's import transform
	var hb := hero.global_basis.orthonormalized() if hero else Basis()
	var rel := hb.inverse() * sk.global_basis.orthonormalized()
	for side in [["LeftUpperLeg", "LeftLowerLeg", 1.0], ["RightUpperLeg", "RightLowerLeg", -1.0]]:
		var thigh := sk.find_bone(side[0])
		var shin := sk.find_bone(side[1])
		if thigh < 0:
			continue
		var r_hero := Basis(Vector3.UP, SPREAD * side[2]) * Basis(Vector3.RIGHT, LOWER)
		_turn(sk, thigh, rel.inverse() * r_hero * rel)
		if shin >= 0:
			_turn(sk, shin, rel.inverse() * Basis(Vector3.RIGHT, SHIN_BACK) * rel)

## Rotates a bone in skeleton space about its own joint.
func _turn(sk: Skeleton3D, bone: int, r: Basis) -> void:
	var g := sk.get_bone_global_pose(bone)
	g.basis = r * g.basis
	sk.set_bone_global_pose(bone, g)
