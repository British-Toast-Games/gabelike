extends Node3D
# One-shot impact effect for a whip crack. The sparks, dust, flash and ring are
# set up on their nodes in WhipCrack.tscn; this script aims the effect, plays
# the fade and frees itself when done.

# Fade vars
const FLASH_TIME = 0.15
const RING_TIME = 0.25
const RING_GROWTH = 5.0     # ring ends up this many times its start size
const LIFETIME = 0.6        # free after this long (keep >= longest particle lifetime)

var normal = Vector3.UP
var on_surface = true       # false = cracked in mid-air, so no dust

@onready var flash = $Flash
@onready var ring = $Ring


func _ready():
	_align_to_normal()
	$Sparks.emitting = true
	$Dust.emitting = on_surface

	var tw = create_tween().set_parallel(true)
	tw.tween_property(flash, "light_energy", 0.0, FLASH_TIME)
	tw.tween_property(ring, "scale", ring.scale * Vector3(RING_GROWTH, 1, RING_GROWTH), RING_TIME) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(ring.material_override, "albedo_color:a", 0.0, RING_TIME)
	tw.chain().tween_callback(queue_free).set_delay(LIFETIME - RING_TIME)


# Tilt the effect so it sprays out of walls/slopes, not just straight up
func _align_to_normal():
	var y = normal.normalized()
	var ref = Vector3.UP if abs(y.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT
	var x = ref.cross(y).normalized()
	basis = Basis(x, y, x.cross(y))
