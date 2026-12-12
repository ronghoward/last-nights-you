class_name Days
extends RefCounted
## Names and colours for the nights of the week.

const DAYS: Array[String] = ["MON", "TUE", "WED", "THU", "FRI", "SAT", "SUN"]
const DAY_NAMES: Array[String] = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]
const DAY_COLORS: Array[Color] = [
	Color(0.48, 0.66, 0.98), Color(0.98, 0.62, 0.42), Color(0.50, 0.86, 0.60), Color(0.94, 0.52, 0.72),
	Color(0.96, 0.84, 0.42), Color(0.66, 0.54, 0.96), Color(0.44, 0.86, 0.88),
]


static func day_index(night: int) -> int:
	return (night - 1) % 7


static func day_name(night: int) -> String:
	var name_of := DAY_NAMES[day_index(night)]
	return name_of if night <= 7 else "%s (week %d)" % [name_of, (night - 1) / 7 + 1]


static func day_color(night: int) -> Color:
	return DAY_COLORS[day_index(night)]
