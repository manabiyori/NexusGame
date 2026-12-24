class_name HeroModel
extends Node3D
## The player's body: a Quaternius base character (male/female) with hair and outfit
## parts skinned onto its skeleton, animated by the retargeted UAL library.
## Bones carry Godot humanoid profile names (Hips, RightHand, Head...).

const BODY := {
	&"male": "res://assets/characters/hero/base/Superhero_Male_FullBody.gltf",
	&"female": "res://assets/characters/hero/base/Superhero_Female_FullBody.gltf",
}
const ANIMS := "res://assets/characters/ual/AnimationLibrary_Godot_Standard.gltf"
const OUTFIT_DIR := "res://assets/characters/hero/outfit/%s.gltf"
const EYEBROWS := {&"male": "Eyebrows_Regular", &"female": "Eyebrows_Female"}
## Youthful "beginner traveler" proportions on the heroic base: a slightly larger head.
const HEAD_SCALE := {&"male": 1.06, &"female": 1.1}

## Body regions by humanoid bone; outfits replace the skin of every region not listed as shown.
const REGIONS := {
	&"head": ["Head", "Neck", "LeftEye", "RightEye", "Jaw"],
	&"hands": ["Hand", "Thumb", "Index", "Middle", "Ring", "Little"],
	&"forearms": ["LowerArm"],
	&"upperarms": ["UpperArm", "Shoulder"],
	&"torso": ["Hips", "Spine", "Chest", "UpperChest"],
	&"legs": ["UpperLeg", "LowerLeg"],
	&"feet": ["Foot", "Toes"],
}

const LOOPED := ["Driving", "Idle", "Idle_Talking", "Jog_Fwd", "Sprint", "Jump", "Walk", "Swim_Fwd", "Swim_Idle", "Swim_Tread", "Push"]

static var _library: AnimationLibrary
static var _masked := {} ## "sex|regions" -> ArrayMesh

var look := HeroLook.new()
var skeleton: Skeleton3D
var anim: AnimationPlayer
var _body_root: Node3D
var _outfit_meshes: Array[MeshInstance3D] = []
var _body_mesh: MeshInstance3D
var _full_body: Mesh
var _ride_legs: RideLegs

func build(l: HeroLook) -> void:
	look = l
	if _body_root:
		_body_root.free()
	_outfit_meshes.clear()
	_body_root = (load(BODY[look.sex]) as PackedScene).instantiate()
	add_child(_body_root)
	skeleton = _body_root.find_child("*Skeleton*", true, false)
	for mi in skeleton.get_children():
		if mi is MeshInstance3D and not (mi.name in ["Eyes", "Eyebrows"]):
			_body_mesh = mi
	_full_body = _body_mesh.mesh
	for c in skeleton.get_children():
		if c is MeshInstance3D and c.name == "Eyebrows":
			c.queue_free() # replaced by the per-sex brow so its colour can follow the hair
	var hc: Color = HeroLook.HAIR_COLORS[look.hair_color]
	_attach(look.hair_file(), hc, null)
	_attach("res://assets/characters/hero/hair/%s.gltf" % EYEBROWS[look.sex], hc.darkened(0.25), null)
	var hb := skeleton.find_bone("Head")
	if hb >= 0:
		var s: float = HEAD_SCALE[look.sex]
		skeleton.set_bone_pose_scale(hb, Vector3.ONE * s)
	anim = AnimationPlayer.new()
	anim.name = "AnimationPlayer"
	_body_root.add_child(anim)
	anim.root_node = NodePath("..")
	anim.add_animation_library(&"", _anim_library())
	_ride_legs = RideLegs.new()
	_ride_legs.hero = self
	_ride_legs.active = false
	skeleton.add_child(_ride_legs)

## Riding seat: legs astride, hips moved onto the saddle point (see Horse.SADDLE_Y).
func set_riding(on: bool) -> void:
	if _ride_legs:
		_ride_legs.active = on

## Skins every mesh of a glTF onto our skeleton; returns the meshes added.
func _attach(path: String, tint: Variant, list: Variant) -> Array[MeshInstance3D]:
	var added: Array[MeshInstance3D] = []
	if not ResourceLoader.exists(path):
		push_warning("HeroModel: missing " + path)
		return added
	var src: Node = (load(path) as PackedScene).instantiate()
	for mi in src.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		m.owner = null
		m.get_parent().remove_child(m)
		skeleton.add_child(m)
		m.skeleton = NodePath("..")
		if tint is Color:
			for i in m.mesh.get_surface_count():
				var base := m.mesh.surface_get_material(i)
				if base is StandardMaterial3D:
					var mat := (base as StandardMaterial3D).duplicate() as StandardMaterial3D
					mat.albedo_color = tint
					m.set_surface_override_material(i, mat)
		added.append(m)
	src.free()
	if list is Array:
		(list as Array).append_array(added)
	return added

## Dresses the hero in the given outfit parts (file stems, e.g. "Male_Ranger_Body"),
## showing bare skin only in `skin` regions (keys of REGIONS).
func set_outfit(parts: Array, tint: Color = Color.WHITE, skin: Array = []) -> void:
	show_body(skin if not parts.is_empty() else REGIONS.keys())
	for m in _outfit_meshes:
		if is_instance_valid(m):
			m.queue_free()
	_outfit_meshes.clear()
	for p in parts:
		_attach(OUTFIT_DIR % p, tint if tint != Color.WHITE else null, _outfit_meshes)

## Shows only the body triangles whose dominant bone lies in the given regions.
func show_body(regions: Array) -> void:
	if regions.size() >= REGIONS.size():
		_body_mesh.mesh = _full_body
		return
	var sorted := regions.duplicate()
	sorted.sort()
	var key := "%s|%s" % [look.sex, ",".join(sorted)]
	if not _masked.has(key):
		_masked[key] = _mask_mesh(_full_body, _body_mesh.skin, regions)
	_body_mesh.mesh = _masked[key]

func _mask_mesh(src: Mesh, skin: Skin, regions: Array) -> ArrayMesh:
	var words: Array[String] = []
	for r in regions:
		for w in REGIONS[r]:
			words.append(w)
	var keep_bind := {}
	for b in skin.get_bind_count():
		var bn := String(skin.get_bind_name(b))
		if bn == "":
			bn = skeleton.get_bone_name(skin.get_bind_bone(b))
		for w in words:
			if bn.contains(w):
				keep_bind[b] = true
				break
	var out := ArrayMesh.new()
	for si in src.get_surface_count():
		var arr: Array = src.surface_get_arrays(si)
		var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		var vcount: int = (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		var per := bones.size() / maxi(1, vcount)
		var keep_v := PackedByteArray()
		keep_v.resize(vcount)
		for v in vcount:
			var best := 0
			for k in range(1, per):
				if weights[v * per + k] > weights[v * per + best]:
					best = k
			keep_v[v] = 1 if keep_bind.has(bones[v * per + best]) else 0
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var kept := PackedInt32Array()
		for t in range(0, idx.size(), 3):
			if keep_v[idx[t]] or keep_v[idx[t + 1]] or keep_v[idx[t + 2]]:
				kept.append_array([idx[t], idx[t + 1], idx[t + 2]])
		arr[Mesh.ARRAY_INDEX] = kept
		for c in [Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3]:
			arr[c] = null
		var flags := Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if per == 8 else 0
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, flags)
		out.surface_set_material(si, src.surface_get_material(si))
	return out

## 起動の場面で: 動きの一覧と、体の隠し方（服の下）を前もって作っておく。
## looks: [[sex, armor], ...]。木に入れない人形を作って捨てるだけ（結果は static のキャッシュに残る）。
static func warm(looks: Array) -> void:
	_anim_library()
	for lk in looks:
		var l := HeroLook.new()
		l.sex = lk[0]
		var h := HeroModel.new()
		h.build(l)
		h.set_outfit(OutfitDb.parts(l.sex, lk[1]), OutfitDb.tint(lk[1]), OutfitDb.skin(l.sex, lk[1]))
		h.queue_free()

static func _anim_library() -> AnimationLibrary:
	if _library == null:
		var ual: Node = (load(ANIMS) as PackedScene).instantiate()
		var ap: AnimationPlayer = ual.find_child("AnimationPlayer", true, false)
		_library = ap.get_animation_library(&"").duplicate(true)
		ual.free()
		# Only bone tracks transfer: the UAL skeleton path differs from ours.
		for n in _library.get_animation_list():
			var a := _library.get_animation(n)
			for t in range(a.get_track_count() - 1, -1, -1):
				var path := String(a.track_get_path(t))
				var colon := path.find(":")
				if colon < 0:
					a.remove_track(t)
					continue
				a.track_set_path(t, NodePath("%GeneralSkeleton" + path.substr(colon)))
		_add_tread(_library)
		for n in LOOPED:
			if _library.has_animation(n):
				_library.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	return _library

## 4-7: "Swim_Tread" — treading water with the arms low and sculling, made from Swim_Idle (whose
## arms stand straight out, like a T) with the upper arms turned part way to Idle's hanging arms.
const TREAD_ARMS := 0.55 ## how far the upper arms go toward Idle's
const TREAD_FOREARMS := 0.3
static func _add_tread(lib: AnimationLibrary) -> void:
	if not lib.has_animation(&"Swim_Idle") or not lib.has_animation(&"Idle"):
		return
	var tread: Animation = lib.get_animation(&"Swim_Idle").duplicate(true)
	var idle := lib.get_animation(&"Idle")
	for bone in ["LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm"]:
		var path := NodePath("%GeneralSkeleton:" + bone)
		var t := tread.find_track(path, Animation.TYPE_ROTATION_3D)
		var i := idle.find_track(path, Animation.TYPE_ROTATION_3D)
		if t < 0 or i < 0:
			continue
		var k: float = TREAD_FOREARMS if bone.ends_with("LowerArm") else TREAD_ARMS
		for key in tread.track_get_key_count(t):
			var q: Quaternion = tread.track_get_key_value(t, key)
			var to: Quaternion = idle.rotation_track_interpolate(i, fmod(tread.track_get_key_time(t, key), idle.length))
			tread.track_set_key_value(t, key, q.slerp(to, k))
	lib.add_animation(&"Swim_Tread", tread)
