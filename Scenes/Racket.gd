extends Node3D
# Tennis racket. Short range and slower than the whips, but hits hard.
# Its range is the HitSphere's position and size.

signal hit

const DAMAGE = 3

# Timing vars (seconds)
const WINDUP_TIME = 0.12    # racket goes back
const SWING_TIME = 0.08     # racket comes down, then hits
const RECOVER_TIME = 0.3    # racket returns to rest

# Pose vars (degrees). The rest pose is the Model's rotation in the inspector.
const WINDUP_POSE = Vector3(35, 0, -35)
const SWING_POSE = Vector3(-75, 0, 45)

var swing

@onready var model = $Model
@onready var hit_sphere = $HitSphere
@onready var rest_pose = model.rotation_degrees

# The whole attack, in order. Does nothing if the last swing isn't finished.
func attack():
	if swing and swing.is_running():
		return
	swing = create_tween()
	swing.tween_property(model, "rotation_degrees", WINDUP_POSE, WINDUP_TIME)
	swing.tween_property(model, "rotation_degrees", SWING_POSE, SWING_TIME)
	swing.tween_callback(land_hit)
	swing.tween_property(model, "rotation_degrees", rest_pose, RECOVER_TIME)

func land_hit():
	if visible and hit_sphere.hurt_enemies(DAMAGE):
		hit.emit()
