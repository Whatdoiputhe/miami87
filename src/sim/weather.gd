class_name Weather
## Hourly Markov chain per season. States: clear, cloudy, rain, storm.

enum {CLEAR, CLOUDY, RAIN, STORM}
const NAMES := ["clear", "cloudy", "rain", "thunderstorm"]
const RAIN_MM := [0.0, 0.0, 1.8, 7.0]
const DRY := [[.945, .050, .004, .001], [.20, .735, .055, .010], [.10, .42, .40, .08], [.08, .37, .40, .15]]
const WET_NIGHT := [[.92, .07, .008, .002], [.30, .64, .05, .01], [.22, .46, .27, .05], [.15, .40, .35, .10]]
const WET_AFTERNOON := [[.66, .28, .03, .03], [.12, .54, .17, .17], [.09, .33, .38, .20], [.08, .30, .36, .26]]

var state := CLEAR
var hour_mark := -1
var rain := 0.0        ## 0..1, eased toward the state
var cloud := .1
var wetness := 0.0     ## how wet outdoor surfaces are
var wind := .2
var temp_c := 28.0
var total_mm := 0.0
var gale := 0.0        ## a named storm overhead, 1 at its worst

static func wet_season(month: int) -> bool:
	return month >= 5 and month <= 10

func step(clock: SimClock, rng: RandomNumberGenerator, game_seconds: float) -> void:
	var h := int(clock.unix() / 3600)
	if h != hour_mark:
		hour_mark = h
		var hr := clock.hour()
		var t: Array = DRY
		if wet_season(clock.date().month):
			t = WET_AFTERNOON if hr >= 13.0 and hr < 19.0 else WET_NIGHT
		var r := rng.randf()
		for i in 4:
			r -= t[state][i]
			if r <= 0.0:
				state = i
				break
		total_mm += RAIN_MM[state] * rng.randf_range(.5, 1.5)
		wind = clampf(wind + rng.randf_range(-.12, .12) + (.15 if state == STORM else -.02), .05, 1.0)
		var season := cos((clock.date().month - 7.6) / 12.0 * TAU)
		temp_c = 24.6 + 4.2 * season + 3.4 * cos((hr - 15.0) / 24.0 * TAU) - (3.0 if state >= RAIN else 0.0)
	if gale > .3: state = STORM; wind = maxf(wind, .6 + .4 * gale)
	var k := 1.0 - exp(-game_seconds / 420.0)
	rain = lerpf(rain, [0.0, 0.0, .45, 1.0][state], k)
	if rain < .004: rain = 0.0
	cloud = lerpf(cloud, [.10, .65, .9, 1.0][state], k)
	wetness = clampf(wetness + (rain * game_seconds / 500.0 if rain > .03 else -game_seconds / 7200.0 * (1.0 + clock.daylight())), 0.0, 1.0)
