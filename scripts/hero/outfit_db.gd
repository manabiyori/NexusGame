class_name OutfitDb
extends RefCounted
## Which Quaternius outfit parts (and tint) each armour puts on the hero.
## The free pack has two outfits (Peasant, Ranger); tiers mix their parts.

const _P := ["Peasant_Body", "Peasant_Arms", "Peasant_Legs", "Peasant_Feet"]
const _LEATHER := ["Ranger_Body", "Ranger_Body_Belts", "Peasant_Arms", "Ranger_Legs", "Ranger_Feet_Boots"]
const _FULL := ["Ranger_Body", "Ranger_Body_Belts", "Ranger_Arms", "Ranger_Arms_Bracer",
	"Ranger_Legs", "Ranger_Feet_Boots", "Ranger_Feet_KneePads", "Ranger_Acc_Pauldron"]

const OUTFITS := {
	&"traveler_coat": [_P, Color.WHITE],
	&"leather_vest": [_LEATHER, Color.WHITE],
	&"scale_mail": [_FULL, Color(0.62, 0.78, 0.92)],
	&"barkplate": [_FULL + ["Ranger_Head_Hood"], Color(0.80, 0.62, 0.42)],
	&"stormhide_mail": [_FULL, Color(0.95, 0.9, 0.74)],
	&"marshscale_mail": [_FULL + ["Ranger_Head_Hood"], Color(0.46, 0.72, 0.64)],
	&"elder_robe": [_P + ["Ranger_Head_Hood"], Color(0.6, 0.56, 0.74)],
	&"windward_garb": [_FULL + ["Ranger_Head_Hood"], Color(1.0, 0.86, 0.56)],
	&"cloudcotton_cloak": [_FULL + ["Ranger_Head_Hood"], Color(0.92, 0.95, 1.0)],
	&"wyrmstone_mantle": [_FULL + ["Ranger_Head_Hood"], Color(0.7, 0.84, 0.95)],
	&"tidewarden_mail": [_FULL, Color(0.6, 0.82, 0.9)],
	&"abyssscale_mail": [_FULL, Color(0.42, 0.55, 0.72)],
	&"weaver_robe": [_FULL + ["Ranger_Head_Hood"], Color(0.78, 0.74, 0.96)],
	&"mended_mail": [_FULL, Color(0.72, 0.68, 0.82)],
	&"threadbound_mail": [_FULL, Color(0.9, 0.78, 0.55)],
}
## The female files spell two parts differently.
const _FEMALE_NAMES := {"Ranger_Acc_Pauldron": "Ranger_Acc_Pauldrons", "Ranger_Feet_KneePads": "Ranger_Feet_Kneepads"}

static func parts(sex: StringName, armor: StringName) -> Array:
	var stems: Array = OUTFITS.get(armor, OUTFITS[&"traveler_coat"])[0]
	var prefix := "Female_" if sex == &"female" else "Male_"
	var out := []
	for s in stems:
		var n: String = _FEMALE_NAMES.get(s, s) if sex == &"female" else s
		out.append(prefix + n)
	return out

## Bare-skin body regions per outfit and sex (HeroModel.REGIONS keys).
const SKIN := {
	&"traveler_coat": {&"male": [&"head", &"hands", &"forearms"], &"female": [&"head", &"hands"]},
	&"leather_vest": {&"male": [&"head", &"hands", &"forearms"], &"female": [&"head", &"hands"]},
}

static func skin(sex: StringName, armor: StringName) -> Array:
	var d: Dictionary = SKIN.get(armor, {})
	return d.get(sex, [&"head", &"hands"])

static func tint(armor: StringName) -> Color:
	return OUTFITS.get(armor, [[], Color.WHITE])[1]
