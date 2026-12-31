class_name SimClock
## Calendar time, the sun over Miami, and what kind of day it is.

const START := {"year": 1987, "month": 6, "day": 12, "hour": 19, "minute": 40, "second": 0}
const LAT := 25.77
const LON := -80.19
const DAYS := ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
const MONTHS := ["", "January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
const HOLIDAYS := {"1-1": "New Year's Day", "7-4": "Independence Day", "9-7": "Labor Day", "11-26": "Thanksgiving", "12-25": "Christmas"}

## Game seconds since the start date. Everything else derives from this.
var seconds := 0.0
var _cache_day := -1
var _date := {}

static func start_unix() -> int:
	return Time.get_unix_time_from_datetime_dict(START)

func unix() -> int:
	return start_unix() + int(seconds)

func date() -> Dictionary:
	var d := unix() / 86400
	if d != _cache_day:
		_cache_day = d
		_date = Time.get_datetime_dict_from_unix_time(d * 86400)
	return _date

## Local wall-clock hour, 0..24.
func hour() -> float:
	return fposmod(float(start_unix() % 86400) + seconds, 86400.0) / 3600.0

func day_index() -> int:
	return unix() / 86400 - start_unix() / 86400

func weekday() -> int:
	return date().weekday

func is_weekend() -> bool:
	return weekday() == 0 or weekday() == 6

## How much is going up over the city: 0 none, .3 a few people with a few rockets, 1 the show over the bay.
func fireworks() -> float:
	var h := hour(); var d := date(); var k: int = d.month * 100 + d.day
	if k == 704: return 1.0 if h > 21.0 and h < 21.75 else .45 if h > 20.3 else .12 if h > 19.0 else 0.0
	if k == 705: return .30 if h < 1.5 else 0.0
	if k == 703 or k == 1230: return .10 if h > 20.5 else 0.0
	if k == 1231: return 1.0 if h > 23.96 else .30 if h > 21.0 else 0.0
	if k == 101: return 1.0 if h < .55 else .40 if h < 1.3 else .15 if h < 2.5 else 0.0
	return 0.0

func holiday() -> String:
	return HOLIDAYS.get("%d-%d" % [date().month, date().day], "")

func is_payday() -> bool:
	return date().day == 1 or date().day == 15

func time_text() -> String:
	var h := int(hour()); var m := int(fmod(hour(), 1.0) * 60.0)
	return "%d:%02d %s" % [12 if h % 12 == 0 else h % 12, m, "AM" if h < 12 else "PM"]

func date_text() -> String:
	return "%s, %s %d, %d" % [DAYS[weekday()], MONTHS[date().month], date().day, date().year]

static func is_dst(year: int, month: int, day: int) -> bool:
	# 1987 rule: first Sunday in April to last Sunday in October.
	if month < 4 or month > 10: return false
	if month > 4 and month < 10: return true
	var wd: int = Time.get_datetime_dict_from_unix_time(Time.get_unix_time_from_datetime_dict({"year": year, "month": month, "day": day, "hour": 0, "minute": 0, "second": 0})).weekday
	return day - wd > 0 if month == 4 else not (day - wd + 7 > 31)

static func _solar(year: int, month: int, day: int) -> Vector2:
	## x = declination (radians), y = equation of time (minutes). NOAA low-accuracy series.
	var jd := float(Time.get_unix_time_from_datetime_dict({"year": year, "month": month, "day": day, "hour": 17, "minute": 0, "second": 0})) / 86400.0 + 2440587.5
	var c := (jd - 2451545.0) / 36525.0
	var l := deg_to_rad(fposmod(280.46646 + c * 36000.76983, 360.0))
	var m := deg_to_rad(357.52911 + c * 35999.05029)
	var e := .016708634 - c * .000042037
	var eq := deg_to_rad(1.914602 * sin(m) + .019993 * sin(2 * m) + .000289 * sin(3 * m))
	var lam := l + eq - deg_to_rad(.00569)
	var ob := deg_to_rad(23.439291 - .0130042 * c)
	var decl := asin(sin(ob) * sin(lam))
	var y := pow(tan(ob / 2), 2)
	var eot := 4.0 * rad_to_deg(y * sin(2 * l) - 2 * e * sin(m) + 4 * e * y * sin(m) * cos(2 * l) - .5 * y * y * sin(4 * l) - 1.25 * e * e * sin(2 * m))
	return Vector2(decl, eot)

## Local clock hours of (sunrise, sunset).
static func sun_times(year: int, month: int, day: int) -> Vector2:
	var s := _solar(year, month, day)
	var lat := deg_to_rad(LAT)
	var ha := rad_to_deg(acos(cos(deg_to_rad(90.833)) / (cos(lat) * cos(s.x)) - tan(lat) * tan(s.x)))
	var noon := (720.0 - 4.0 * LON - s.y) / 60.0 - 5.0 + (1.0 if is_dst(year, month, day) else 0.0)
	return Vector2(noon - ha / 15.0, noon + ha / 15.0)

## Sun as (elevation, azimuth clockwise from north) in radians.
func sun() -> Vector2:
	var d := date()
	var s := _solar(d.year, d.month, d.day)
	var noon := (720.0 - 4.0 * LON - s.y) / 60.0 - 5.0 + (1.0 if is_dst(d.year, d.month, d.day) else 0.0)
	var ha := deg_to_rad((hour() - noon) * 15.0)
	var lat := deg_to_rad(LAT)
	var el := asin(sin(lat) * sin(s.x) + cos(lat) * cos(s.x) * cos(ha))
	var az := atan2(-sin(ha), tan(s.x) * cos(lat) - sin(lat) * cos(ha))
	return Vector2(el, fposmod(az, TAU))

## 0 at night, 1 in full day.
func daylight() -> float:
	return smoothstep(-.10, .16, sun().x)
