extends Node3D
# One whip, used once per hand under the player's camera. This script does the
# attack. Whip.gdshader only draws it, as a curve from the hand to the tip.
#
# Set in the inspector:
#   reach            - Target Position on AimRay (Scene.tscn, under Whips)
#   hit size         - the sphere on HitSphere (Whip.tscn)
#   color, thickness - the material on Strands (Whip.tscn)

signal cracked

@export var side = 1        # -1 = left hand, 1 = right hand

# Attack vars
const DAMAGE = 1
const KNOCKBACK = 3.0       # speed enemies are thrown back at

# Timing vars (seconds). If these add up to more than twice ATTACK_INTERVAL in
# Whips.gd, the swings come out uneven, so raise that too.
const RAISE_TIME = 0.1      # whip rises over the shoulder
const LASH_TIME = 0.13      # whip snaps forward, then cracks
const HOLD_TIME = 0.1       # whip stays stretched out
const REEL_TIME = 0.14      # whip pulls back into the hand

# Shape vars (x = outwards, y = up, z = backwards)
const RAISED_BEND = Vector3(0.6, 0.75, -0.55)
const RAISED_TIP = Vector3(0, 1.5, 0.5)
const ARCH = 0.22           # how high the whip bows, per meter of distance (0 breaks it)

const CrackScene = preload("res://weapons/whip/WhipCrack.tscn")

var grow = 0.0              # 0 = all in the hand, 1 = full length
var lash = 0.0              # 0 = raised, 1 = stretched out to the target
var target = Vector3.ZERO

@onready var aim_ray = $"../AimRay"
@onready var hit_sphere = $HitSphere
@onready var material = $Strands.material_override


# The whole attack, in order. Returns false if this whip is still busy.
func strike():
	if visible:
		return false
	show()
	lash = 0.0

	var tw = create_tween()
	tw.tween_property(self, "grow", 1.0, RAISE_TIME)
	tw.tween_property(self, "lash", 1.0, LASH_TIME)
	tw.tween_callback(crack)
	tw.tween_interval(HOLD_TIME)
	tw.tween_property(self, "grow", 0.0, REEL_TIME)
	tw.tween_callback(hide)
	return true


func _process(_delta):
	if not visible:
		return
	if lash < 1.0: # follow the crosshair until the crack
		aim()

	var mirror = Vector3(side, 1, 1) # flips x for the left hand
	var end_tip = to_local(target)
	var end_bend = end_tip * 0.5 + Vector3.UP * ARCH * end_tip.length()

	# The bend snaps forward first and the tip follows late, like a real whip
	var bend = (RAISED_BEND * mirror).lerp(end_bend, ease(lash, 0.3))
	var tip = (RAISED_TIP * mirror).lerp(end_tip, smoothstep(0.4, 0.9, lash))

	material.set_shader_parameter("bend", bend)
	material.set_shader_parameter("tip", tip)
	material.set_shader_parameter("grow", grow)


# Target whatever is under the crosshair, or mid-air if nothing is in reach
func aim():
	aim_ray.force_raycast_update()
	if aim_ray.is_colliding():
		target = aim_ray.get_collision_point()
	else:
		target = aim_ray.to_global(aim_ray.target_position)


func crack():
	if not is_visible_in_tree(): # weapons were swapped mid-swing
		return
	aim() # the crack can come a frame after the last aim, so update it

	var effect = CrackScene.instantiate()
	effect.position = target
	effect.on_surface = aim_ray.is_colliding()
	if effect.on_surface:
		effect.normal = aim_ray.get_collision_normal()
	else:
		effect.normal = -global_basis.z
	get_tree().current_scene.add_child(effect)

	# Damage every enemy near the impact
	hit_sphere.global_position = target
	hit_sphere.hurt_enemies(DAMAGE, KNOCKBACK)

	cracked.emit()
