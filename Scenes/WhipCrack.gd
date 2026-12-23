extends Node3D
# One-shot impact effect for a whip crack. Whip.gd sets these before adding it.

var normal = Vector3.UP     # the effect sprays out in this direction
var on_surface = true       # false = cracked in mid-air, so no dust

# Fade vars (seconds)
const FLASH_TIME = 0.15
const RING_TIME = 0.25
const LIFETIME = 0.6        # keep this longer than the dust's lifetime

@onready var ring = $Ring

func _ready():
	quaternion = Quaternion(Vector3.UP, normal)
	$Dust.emitting = on_surface

	var tw = create_tween().set_parallel()
	tw.tween_property($Flash, "light_energy", 0.0, FLASH_TIME)
	tw.tween_property(ring, "scale", Vector3(5, 0.2, 5), RING_TIME).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(ring.material_override, "albedo_color:a", 0.0, RING_TIME)
	tw.tween_callback(queue_free).set_delay(LIFETIME)
