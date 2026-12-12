class_name DayCycle
extends RefCounted
## Time of day: 0 = midnight, 0.25 = sunrise, 0.5 = noon, 0.75 = sunset.

const DAY_LENGTH := 1200.0
const MAX_ELEVATION := 70.0

var time_of_day := 0.3

func advance(delta: float) -> void:
	time_of_day = fposmod(time_of_day + delta / DAY_LENGTH, 1.0)

func sun_elevation_deg() -> float:
	return -MAX_ELEVATION * cos(TAU * time_of_day)

## Sun moves east -> west across the day.
func sun_azimuth_deg() -> float:
	return 90.0 - time_of_day * 360.0

func is_night() -> bool:
	return sun_elevation_deg() < -5.0
