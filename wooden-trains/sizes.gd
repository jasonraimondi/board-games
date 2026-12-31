extends RefCounted

## How much smaller than its model each toy is, by scale. In the true scale of the train, whose cars are 8 m long, a duck would be no
## larger than a grain of rice, so the small toys are larger than that. In every scale they keep the order of nature: a cow is shorter
## than a car, and a car shorter than a wagon.
## Only what is seen and touched has these sizes. The cells of a toy, the room in which it walks and the traffic are the same in every
## scale, as the largest toys need them, so any table fits any scale.
const SCALES := {
	"large": {
		"car": Vector3.ONE * 0.55,
		"horse": Vector3.ONE * 0.468,
		"cow": Vector3.ONE * 0.453,
		"pig": Vector3.ONE * 0.449,
		"sheep": Vector3.ONE * 0.447,
		"dog": Vector3.ONE * 0.417,
		"duck": Vector3.ONE * 0.424,
		"farmer": Vector3.ONE * 0.583,
		"conductor": Vector3.ONE * 0.566,
		"girl": Vector3.ONE * 0.607,
		"bush": Vector3.ONE * 0.81,
		# As long as its cell, so that fences in a row are one.
		"fence": Vector3(1, 0.65, 0.85),
	},
}

static func of(kind: String) -> Vector3:
	return SCALES.large.get(kind, Vector3.ONE)
