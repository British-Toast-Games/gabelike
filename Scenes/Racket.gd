extends Node3D
# Tennis racket. Short range and slower than the whips, but hits hard.
#
# Set in the editor:
#   swing - the "swing" animation. It moves Hand, shows Swoosh and calls land_hit().
#           Its first and last keys are the resting pose, so change those along with
#           Hand itself. Go back to time 0 before saving.
#   range - HitSphere's position and radius
#   model - RacketModel.tscn, also used by the pickup. To use your own, replace the
#           parts inside it: grip at the origin, head up (+Y), strings facing Z and
#           their middle about 0.38 m above the grip.

signal hit

const DAMAGE = 3

@onready var animation = $AnimationPlayer
@onready var hit_sphere = $HitSphere

func attack():
	if not animation.is_playing():
		animation.play("swing")

func land_hit():
	if visible and hit_sphere.hurt_enemies(DAMAGE):
		hit.emit()
