class_name RealmRules
extends RefCounted
## Who may go into a realm (checked when [E] is pressed at its entrance).

## {"ok": bool, "reason": String}. `powers`: Powers, `studies`: Studies.
static func can_enter(kind: StringName, powers, studies) -> Dictionary:
	match kind:
		&"sky":
			if not powers.has(&"wind_ride"):
				return {"ok": false, "reason": "風乗りの力が無ければ入れない"}
		&"deep":
			if not powers.has(&"water_breath"):
				return {"ok": false, "reason": "水息の力が無ければ入れない"}
		&"city":
			if powers.count() < 4:
				return {"ok": false, "reason": "霧が深くて、門が見えない（四つの力がそろうまで）"}
			if studies == null or not studies.unlocked(&"forgotten_gate"):
				return {"ok": false, "reason": "門に刻まれた文字が読めず、霧が晴れない（考古学 Lv5）"}
		_:
			return {"ok": false, "reason": "ここからは入れない"}
	return {"ok": true, "reason": ""}
