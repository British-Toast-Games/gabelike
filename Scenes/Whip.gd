extends Node3D
# One whip made of braided tendon-like strands. Lives in Whip.tscn, instanced
# once per hand under the camera. Call strike() to wind up and lash out where
# the player is looking, cracking against a surface if one is within reach, or
# in mid-air if not. Colour and shine are set on the Mesh node's material.

signal cracked(position, hits)

# Which hand this whip is in: -1 = left, 1 = right
@export var side = 1

# Attack vars
const REACH = 4.0           # max distance from the eyes the tip can reach
const SIDE_ANGLE = 6.0      # degrees each whip aims left/right of center
const DAMAGE = 10.0
const HIT_RADIUS = 0.8      # size of the hit sphere at the impact point

# Timing vars (seconds)
const WINDUP_TIME = 0.10    # whip rises over the shoulder
const LASH_TIME = 0.13      # whip snaps forward to the target
const LINGER_TIME = 0.10    # whip holds at full extension
const RETRACT_TIME = 0.14   # whip reels back into the hand
const LASH_END = WINDUP_TIME + LASH_TIME
const LINGER_END = LASH_END + LINGER_TIME
const TOTAL_TIME = LINGER_END + RETRACT_TIME

# Swing shape vars
const WINDUP_HEIGHT = 1.5   # how high the whip coils up before the lash
const ARC_HEIGHT = 0.6      # how much the whip loops upward while lashing
const LASH_SWAY = 0.25      # how much the whip loops outward while lashing
const WAVE_LAG = 0.55       # 0 = whole whip moves at once, 1 = tip lags far behind
const SAG_HEIGHT = 0.4      # how high the middle of the whip bows when extended
const SAG_PER_METER = 0.15  # extra bow for every meter of distance
const WOBBLE_AMP = 0.06     # shiver while held at full extension
const WOBBLE_FREQ = 18.0
const WOBBLE_SPEED = 70.0
const RETRACT_LIFT = 0.5    # how much the whip lifts as it reels in

# Look vars
const SEGMENTS = 40         # smoothness along the length
const STRANDS = 3           # number of braided tendon strands
const RING_SIDES = 5        # roundness of each strand
const TWIST = 16.0          # how tightly the strands braid together
const BRAID_RADIUS = 0.02   # how far the strands sit from the center line
const STRAND_RADIUS = 0.012 # thickness of each strand at the handle
const TIP_TAPER = 0.7       # 0 = no taper, 1 = tip comes to a point
const BULGE_AMOUNT = 0.45   # size of the knotty vein bulges
const BULGE_FREQ = 55.0     # how many bulges along the length
const STRIPE_FREQ = 120.0   # density of the tendon striations

const CrackScene = preload("res://Scenes/WhipCrack.tscn")

var t_whip = -1.0           # time into the current swing, < 0 when idle
var target = Vector3.ZERO
var target_normal = Vector3.UP
var hit_surface = false     # false = the tip cracks in mid-air
var has_cracked = false     # also means the target is locked in
var seed_offset = 0.0

var points = PackedVector3Array()
var verts = PackedVector3Array()
var normals = PackedVector3Array()
var colors = PackedColorArray()
var arrays = []
var ring_cos = []
var ring_sin = []

var exclude: Array[RID] = []
var hit_query

@onready var eye = get_parent() # the camera
@onready var mesh_instance = $Mesh
var mesh = ArrayMesh.new()      # rebuilt every frame, so made in code


func _ready():
	mesh_instance.mesh = mesh

	# Ignore the player in raycasts and hit checks
	var node = get_parent()
	while node and not (node is CharacterBody3D):
		node = node.get_parent()
	if node:
		exclude.append(node.get_rid())

	var shape = SphereShape3D.new()
	shape.radius = HIT_RADIUS
	hit_query = PhysicsShapeQueryParameters3D.new()
	hit_query.shape = shape
	hit_query.collide_with_areas = true
	hit_query.exclude = exclude

	for j in RING_SIDES:
		ring_cos.append(cos(j * TAU / RING_SIDES))
		ring_sin.append(sin(j * TAU / RING_SIDES))

	# Which vertices make up each triangle never changes, so build it once.
	# Vertex layout: strand -> point along whip -> side of the ring.
	var vert_count = STRANDS * (SEGMENTS + 1) * RING_SIDES
	points.resize(SEGMENTS + 1)
	verts.resize(vert_count)
	normals.resize(vert_count)
	colors.resize(vert_count)
	var indices = PackedInt32Array()
	for k in STRANDS:
		for i in SEGMENTS:
			var row = (k * (SEGMENTS + 1) + i) * RING_SIDES
			for j in RING_SIDES:
				var a = row + j
				var b = row + (j + 1) % RING_SIDES
				indices.append_array([a, a + RING_SIDES, b + RING_SIDES, a, b + RING_SIDES, b])
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices


func strike():
	if t_whip >= 0.0:
		return false
	t_whip = 0.0
	has_cracked = false
	seed_offset = randf() * 100.0
	mesh_instance.visible = true
	return true


func _process(delta):
	if t_whip < 0.0:
		return
	t_whip += delta

	# The whip is a child of the camera, so its axes follow the player's view
	var aim = -global_transform.basis.z
	var up = global_transform.basis.y
	var right = global_transform.basis.x

	if not has_cracked:
		_find_target(aim.rotated(up, -side * deg_to_rad(SIDE_ANGLE)))
		if t_whip >= LASH_END:
			_crack(aim)

	if t_whip >= TOTAL_TIME:
		t_whip = -1.0
		mesh.clear_surfaces()
		mesh_instance.visible = false
		return

	_compute_points(global_position, aim, up, right)
	_build_mesh(right)


# Aim along the player's view. Crack on the first surface within reach,
# otherwise crack in mid-air at full length.
func _find_target(dir):
	var from = eye.global_position
	var query = PhysicsRayQueryParameters3D.create(from, from + dir * REACH)
	query.exclude = exclude
	var hit = get_world_3d().direct_space_state.intersect_ray(query)
	hit_surface = not hit.is_empty()
	target = hit.position if hit_surface else from + dir * REACH
	target_normal = hit.normal if hit_surface else dir


func _bezier(a, b, c, s):
	var u = 1.0 - s
	return a * (u * u) + b * (2.0 * u * s) + c * (s * s)


func _compute_points(hand, aim, up, right):
	var mid = hand.lerp(target, 0.45) + up * (SAG_HEIGHT + SAG_PER_METER * hand.distance_to(target))

	if t_whip < WINDUP_TIME:
		# Unfurl out of the hand into the raised pose
		var w = ease(t_whip / WINDUP_TIME, 0.5)
		for i in SEGMENTS + 1:
			points[i] = hand + (_coiled(hand, aim, up, right, float(i) / SEGMENTS) - hand) * w
	elif t_whip < LASH_END:
		# Wave travels from handle to tip: the base snaps forward first
		var lash = (t_whip - WINDUP_TIME) / LASH_TIME
		for i in SEGMENTS + 1:
			var s = float(i) / SEGMENTS
			var u = smoothstep(0.0, 1.0, clamp((lash - s * WAVE_LAG) / (1.0 - WAVE_LAG), 0.0, 1.0))
			var arc = sin(u * PI) * s
			points[i] = _coiled(hand, aim, up, right, s).lerp(_bezier(hand, mid, target, s), u) \
				+ up * arc * ARC_HEIGHT \
				+ right * side * arc * LASH_SWAY
	elif t_whip < LINGER_END:
		# Hold the strike for a beat with a fading shiver
		var fade = 1.0 - (t_whip - LASH_END) / LINGER_TIME
		for i in SEGMENTS + 1:
			var s = float(i) / SEGMENTS
			var wob = sin(s * WOBBLE_FREQ - t_whip * WOBBLE_SPEED + seed_offset) * WOBBLE_AMP * s * fade
			points[i] = _bezier(hand, mid, target, s) + up * abs(wob) + right * wob * 0.5
	else:
		# Reel back into the hand along the curve
		var r = ease((t_whip - LINGER_END) / RETRACT_TIME, 2.0)
		for i in SEGMENTS + 1:
			var s = float(i) / SEGMENTS * (1.0 - r)
			points[i] = _bezier(hand, mid, target, s) + up * sin(s * PI) * r * RETRACT_LIFT


# Raised pose: up and over the shoulder, curling outward
func _coiled(hand, aim, up, right, s):
	return hand \
		+ up * (s * WINDUP_HEIGHT) \
		+ aim * (sin(s * PI) * 0.4 - s * 0.5) \
		+ right * side * (sin(s * PI) * 0.3)


func _build_mesh(right):
	# Each ring's orientation is carried over from the previous point so the
	# braid doesn't flip. Start from the camera's right so it stays steady.
	var n = right
	for i in SEGMENTS + 1:
		var s = float(i) / SEGMENTS
		var tangent = (points[min(i + 1, SEGMENTS)] - points[max(i - 1, 0)]).normalized()
		var carried = n - tangent * n.dot(tangent)
		if carried.length_squared() > 1e-8:
			n = carried.normalized()
		var b = tangent.cross(n)
		var braid = BRAID_RADIUS * (1.0 - 0.6 * s)
		var taper = STRAND_RADIUS * (1.0 - TIP_TAPER * s)

		for k in STRANDS:
			var phi = k * TAU / STRANDS + s * TWIST
			var center = points[i] + (n * cos(phi) + b * sin(phi)) * braid
			# Knotty vein-like bulges and striated tendon shading
			var bulge = max(0.0, sin(s * BULGE_FREQ + k * 2.1 + seed_offset))
			var radius = taper * (1.0 + BULGE_AMOUNT * bulge * bulge)
			var stripe = 0.5 + 0.5 * sin(s * STRIPE_FREQ + k * 1.7)
			var col = Color.WHITE.darkened(0.15 + 0.3 * stripe * (1.0 - bulge * 0.5))
			var v = (k * (SEGMENTS + 1) + i) * RING_SIDES
			for j in RING_SIDES:
				var dir = n * ring_cos[j] + b * ring_sin[j]
				verts[v + j] = center + dir * radius
				normals[v + j] = dir
				colors[v + j] = col

	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	mesh.clear_surfaces()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)


func _crack(direction):
	has_cracked = true

	var fx = CrackScene.instantiate()
	fx.normal = target_normal
	fx.on_surface = hit_surface
	fx.position = target # set before adding so particles spawn in the right place
	get_tree().current_scene.add_child(fx)

	# Hit anything with a take_damage() method near the impact point
	hit_query.transform = Transform3D(Basis(), target)
	var hits = []
	for result in get_world_3d().direct_space_state.intersect_shape(hit_query, 16):
		var c = result.collider
		if c and c.has_method("take_damage") and not hits.has(c):
			c.take_damage(DAMAGE, target, direction)
			hits.append(c)

	cracked.emit(target, hits)
