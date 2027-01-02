extends RefCounted

## How much smaller than its model each toy is, by scale. In the true scale of the train, whose cars are 8 m long, a duck would be no
## larger than a grain of rice, so the small toys are larger than that. The first two scales keep the order of nature: a cow is shorter
## than a car, and a car shorter than a wagon. The names are those on the page of the settings and in their file.
## Only what is seen and touched has these sizes. The cells of a toy, the room in which it walks and the traffic are the same in every
## scale, as the largest toys need them, so any table fits any scale.
const SCALES := {
	"in scale": {
		"car": Vector3.ONE * 0.55,
		"truck": Vector3.ONE * 0.55,
		"fire_engine": Vector3.ONE * 0.55,
		"ambulance": Vector3.ONE * 0.55,
		"police_car": Vector3.ONE * 0.55,
		"school_bus": Vector3.ONE * 0.55,
		"garbage_truck": Vector3.ONE * 0.55,
		"tractor": Vector3.ONE * 0.55,
		"horse": Vector3.ONE * 0.468,
		"cow": Vector3.ONE * 0.453,
		"pig": Vector3.ONE * 0.449,
		"sheep": Vector3.ONE * 0.447,
		"dog": Vector3.ONE * 0.417,
		"shepherd": Vector3.ONE * 0.4,
		"duck": Vector3.ONE * 0.424,
		"ball": Vector3.ONE * 0.7,
		"farmer": Vector3.ONE * 0.583,
		"conductor": Vector3.ONE * 0.566,
		"girl": Vector3.ONE * 0.607,
		"boy": Vector3.ONE * 0.607,
		"red_haired_girl": Vector3.ONE * 0.6,
		"grandmother": Vector3.ONE * 0.57,
		"grandfather": Vector3.ONE * 0.6,
		"traveler": Vector3.ONE * 0.57,
		"bush": Vector3.ONE * 0.81,
		# Only lower, so that fences in a row and at a corner meet. All parts of a fence and a gate have this size.
		"fence": Vector3(1, 0.65, 1),
		"bird": Vector3.ONE * 0.85,
	},
	"smaller": {
		"car": Vector3.ONE * 0.55,
		"truck": Vector3.ONE * 0.55,
		"fire_engine": Vector3.ONE * 0.55,
		"ambulance": Vector3.ONE * 0.55,
		"police_car": Vector3.ONE * 0.55,
		"school_bus": Vector3.ONE * 0.55,
		"garbage_truck": Vector3.ONE * 0.55,
		"tractor": Vector3.ONE * 0.55,
		"boat": Vector3.ONE * 0.75,
		"tugboat": Vector3.ONE * 0.75,
		"sailboat": Vector3.ONE * 0.75,
		"ferry": Vector3.ONE * 0.75,
		"fishing_boat": Vector3.ONE * 0.75,
		"horse": Vector3.ONE * 0.394,
		"cow": Vector3.ONE * 0.379,
		"pig": Vector3.ONE * 0.346,
		"sheep": Vector3.ONE * 0.342,
		"dog": Vector3.ONE * 0.306,
		"shepherd": Vector3.ONE * 0.295,
		"duck": Vector3.ONE * 0.288,
		"ball": Vector3.ONE * 0.6,
		"farmer": Vector3.ONE * 0.431,
		"conductor": Vector3.ONE * 0.421,
		"girl": Vector3.ONE * 0.429,
		"boy": Vector3.ONE * 0.429,
		"red_haired_girl": Vector3.ONE * 0.424,
		"grandmother": Vector3.ONE * 0.42,
		"grandfather": Vector3.ONE * 0.428,
		"traveler": Vector3.ONE * 0.421,
		"bush": Vector3.ONE * 0.608,
		"house": Vector3.ONE * 0.795,
		"fence": Vector3(1, 0.45, 1),
		"bird": Vector3.ONE * 0.7,
	},
	# The models as they are. A car beside a road is larger than one on it.
	"big": {},
}
const USUAL := "in scale"

static var shown := USUAL

## A settings file can hold anything.
static func show(scale: Variant) -> void:
	shown = scale if SCALES.has(scale) else USUAL

static func next() -> String:
	var all := SCALES.keys()
	return all[(all.find(shown) + 1) % all.size()]

static func of(kind: String) -> Vector3:
	return SCALES[shown].get("fence" if kind.begins_with("fence") or kind.begins_with("gate") else kind, Vector3.ONE)
