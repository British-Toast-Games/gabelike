extends Node3D
# One-shot impact effect for a whip crack: sparks, dust, a flash of light
# and an expanding shock ring. Frees itself when done.

# Spark vars
const SPARK_COUNT = 26
const SPARK_LIFETIME = 0.35
const SPARK_SIZE = 0.07
const SPARK_SPEED_MIN = 3.0
const SPARK_SPEED_MAX = 7.0
const SPARK_SPREAD = 65.0
const SPARK_GRAVITY = 14.0

# Dust vars
const DUST_COUNT = 14
const DUST_LIFETIME = 0.5
const DUST_SIZE = 0.2
const DUST_SPEED_MIN = 0.8
const DUST_SPEED_MAX = 2.0
const DUST_COLOR = Color(0.45, 0.42, 0.35)

# Flash vars
const FLASH_ENERGY = 4.0
const FLASH_RANGE = 3.0
const FLASH_TIME = 0.15

# Shock ring vars
const RING_START_RADIUS = 0.22
const RING_GROWTH = 5.0     # ring ends up this many times its start size
const RING_TIME = 0.25

var color = Color(1.0, 0.8, 0.15)
var normal = Vector3.UP


func _ready():
	_align_to_normal()

	# Sparks
	var sparks = _make_particles(SPARK_COUNT, SPARK_LIFETIME, SPARK_SIZE, color.lightened(0.4))
	sparks.spread = SPARK_SPREAD
	sparks.initial_velocity_min = SPARK_SPEED_MIN
	sparks.initial_velocity_max = SPARK_SPEED_MAX
	sparks.gravity = Vector3(0, -SPARK_GRAVITY, 0)
	add_child(sparks)

	# Dust puff that shrinks away
	var dust = _make_particles(DUST_COUNT, DUST_LIFETIME, DUST_SIZE, DUST_COLOR)
	dust.spread = 85.0
	dust.initial_velocity_min = DUST_SPEED_MIN
	dust.initial_velocity_max = DUST_SPEED_MAX
	dust.gravity = Vector3(0, 0.5, 0)
	dust.damping_min = 3.0
	dust.damping_max = 5.0
	var shrink = Curve.new()
	shrink.add_point(Vector2(0, 1))
	shrink.add_point(Vector2(1, 0))
	dust.scale_amount_curve = shrink
	add_child(dust)

	# Flash
	var light = OmniLight3D.new()
	light.light_color = color
	light.light_energy = FLASH_ENERGY
	light.omni_range = FLASH_RANGE
	light.position = Vector3.UP * 0.3
	add_child(light)

	# Shock ring
	var ring_mat = StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.albedo_color = color
	var torus = TorusMesh.new()
	torus.inner_radius = RING_START_RADIUS * 0.9
	torus.outer_radius = RING_START_RADIUS * 1.1
	torus.material = ring_mat
	var ring = MeshInstance3D.new()
	ring.mesh = torus
	ring.scale = Vector3(1, 0.2, 1)
	ring.position = Vector3.UP * 0.02
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)

	sparks.emitting = true
	dust.emitting = true

	var tw = create_tween().set_parallel(true)
	tw.tween_property(light, "light_energy", 0.0, FLASH_TIME)
	tw.tween_property(ring, "scale", Vector3(RING_GROWTH, 0.2, RING_GROWTH), RING_TIME) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(ring_mat, "albedo_color:a", 0.0, RING_TIME)

	get_tree().create_timer(1.0).timeout.connect(queue_free)


func _make_particles(amount, lifetime, size, col):
	var p = CPUParticles3D.new()
	p.one_shot = true
	p.emitting = false
	p.amount = amount
	p.lifetime = lifetime
	p.explosiveness = 1.0
	p.local_coords = true
	p.direction = Vector3.UP
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.0
	var mat = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = col
	var box = BoxMesh.new()
	box.size = Vector3.ONE * size
	box.material = mat
	p.mesh = box
	return p


# Tilt the effect so it sprays out of walls/slopes, not just straight up
func _align_to_normal():
	var y = normal.normalized()
	if y.is_equal_approx(Vector3.UP):
		return
	var ref = Vector3.UP if abs(y.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT
	var x = ref.cross(y).normalized()
	var z = x.cross(y).normalized()
	basis = Basis(x, y, z)
