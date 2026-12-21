extends Node3D
# One whip made of braided yellow tendon-like strands.
# Sits at the "hand" position (child of the camera) and draws itself in world
# space. Call strike() to wind up, lash forward and crack against the ground.

signal cracked(position, hits)

# Which hand this whip is in: -1 = left, 1 = right
@export var side = 1

# Attack vars
const REACH = 4.0           # how far in front of the player the tip lands
const SIDE_SPREAD = 0.5     # how far left/right of center each whip lands
const DAMAGE = 10.0
const HIT_RADIUS = 0.8      # size of the hit sphere at the impact point

# Timing vars (seconds)
const WINDUP_TIME = 0.10    # whip rises over the shoulder
const LASH_TIME = 0.13      # whip snaps forward to the ground
const LINGER_TIME = 0.10    # whip lies on the ground
const RETRACT_TIME = 0.14   # whip reels back into the hand

# Swing shape vars
const WINDUP_HEIGHT = 1.5   # how high the whip coils up before the lash
const ARC_HEIGHT = 0.6      # how much the whip loops upward while lashing
const SAG_HEIGHT = 0.4      # how high the middle of the whip arcs when extended
const WOBBLE_AMP = 0.06     # shiver while lying on the ground

# Look vars
const WHIP_COLOR = Color(1.0, 0.8, 0.15)
const GLOW = 0.35           # emission strength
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

const TOTAL_TIME = WINDUP_TIME + LASH_TIME + LINGER_TIME + RETRACT_TIME

const CrackEffect = preload("res://Scenes/WhipCrack.gd")

var t_whip = -1.0           # time into the current swing, < 0 when idle
var target = Vector3.ZERO
var target_normal = Vector3.UP
var target_locked = false
var has_cracked = false
var seed_offset = 0.0
var points = PackedVector3Array()

var player
var mesh
var mesh_instance
var material


func _ready():
	# Walk up the tree to find the player so we can ignore it in raycasts
	player = get_parent()
	while player and not (player is CharacterBody3D):
		player = player.get_parent()

	material = StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.35
	material.emission_enabled = true
	material.emission = WHIP_COLOR
	material.emission_energy_multiplier = GLOW
	material.cull_mode = BaseMaterial3D.CULL_DISABLED

	mesh = ImmediateMesh.new()
	mesh_instance = MeshInstance3D.new()
	mesh_instance.mesh = mesh
	mesh_instance.top_level = true # vertices are written in world space
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh_instance.visible = false
	add_child(mesh_instance)

	points.resize(SEGMENTS + 1)


func is_busy():
	return t_whip >= 0.0


func strike():
	if is_busy():
		return false
	t_whip = 0.0
	has_cracked = false
	target_locked = false
	seed_offset = randf() * 100.0
	mesh_instance.visible = true
	return true


func _process(delta):
	if t_whip < 0.0:
		return
	t_whip += delta
	if t_whip >= TOTAL_TIME:
		t_whip = -1.0
		mesh.clear_surfaces()
		mesh_instance.visible = false
		return

	var hand = global_position
	var forward = -global_transform.basis.z
	forward.y = 0.0
	if forward.length_squared() < 0.0001: # looking straight down
		forward = -global_transform.basis.y
		forward.y = 0.0
	forward = forward.normalized()
	var right = forward.cross(Vector3.UP).normalized()

	if not target_locked:
		_find_target(hand, forward, right)

	_compute_points(hand, forward, right)

	if not has_cracked and t_whip >= WINDUP_TIME + LASH_TIME:
		_crack(forward)

	_build_mesh()


func _exclude():
	var ex: Array[RID] = []
	if player:
		ex.append(player.get_rid())
	return ex


func _find_target(hand, forward, right):
	var space = get_world_3d().direct_space_state
	var base = player.global_position if player else hand + Vector3.DOWN * 1.6
	var probe = base + forward * REACH + right * side * SIDE_SPREAD

	# Drop a ray onto the ground in front of the player
	var down = PhysicsRayQueryParameters3D.create(probe + Vector3.UP * 2.0, probe + Vector3.DOWN * 8.0)
	down.exclude = _exclude()
	var hit = space.intersect_ray(down)
	target = hit.position if hit else probe
	target_normal = hit.normal if hit else Vector3.UP

	# If a wall/block is in the way, crack against that instead
	var line = PhysicsRayQueryParameters3D.create(hand, target)
	line.exclude = _exclude()
	var block = space.intersect_ray(line)
	if block and block.position.distance_to(target) > 0.05:
		target = block.position
		target_normal = block.normal


func _bezier(a, b, c, s):
	var u = 1.0 - s
	return a * (u * u) + b * (2.0 * u * s) + c * (s * s)


func _compute_points(hand, forward, right):
	var dist = hand.distance_to(target)
	var mid = hand.lerp(target, 0.45) + Vector3.UP * (SAG_HEIGHT + 0.15 * dist)

	for i in SEGMENTS + 1:
		var s = float(i) / SEGMENTS # 0 at the handle, 1 at the tip
		var extended = _bezier(hand, mid, target, s)
		# Raised pose: up and over the shoulder, curling outward
		var coiled = hand \
			+ Vector3.UP * (s * WINDUP_HEIGHT) \
			+ forward * (sin(s * PI) * 0.4 - s * 0.5) \
			+ right * side * (sin(s * PI) * 0.3)
		var p

		if t_whip < WINDUP_TIME:
			# Unfurl out of the hand into the raised pose
			var w = ease(t_whip / WINDUP_TIME, 0.5)
			p = hand + (coiled - hand) * w
		elif t_whip < WINDUP_TIME + LASH_TIME:
			# Wave travels from handle to tip: the base snaps forward first
			var lash = (t_whip - WINDUP_TIME) / LASH_TIME
			var u = smoothstep(0.0, 1.0, clamp((lash - s * 0.55) / 0.45, 0.0, 1.0))
			var arc = sin(u * PI) * s
			p = coiled.lerp(extended, u) \
				+ Vector3.UP * arc * ARC_HEIGHT \
				+ right * side * arc * 0.25
		elif t_whip < WINDUP_TIME + LASH_TIME + LINGER_TIME:
			# Lie on the ground for a beat with a fading shiver
			var k = (t_whip - WINDUP_TIME - LASH_TIME) / LINGER_TIME
			var wob = sin(s * 18.0 - t_whip * 70.0 + seed_offset) * WOBBLE_AMP * s * (1.0 - k)
			p = extended + Vector3.UP * abs(wob) + right * wob * 0.5
		else:
			# Reel back into the hand along the curve
			var r = ease((t_whip - WINDUP_TIME - LASH_TIME - LINGER_TIME) / RETRACT_TIME, 2.0)
			var s2 = s * (1.0 - r)
			p = _bezier(hand, mid, target, s2) + Vector3.UP * sin(s2 * PI) * r * 0.5

		points[i] = p


func _crack(forward):
	has_cracked = true
	target_locked = true

	var fx = CrackEffect.new()
	fx.color = WHIP_COLOR
	fx.normal = target_normal
	fx.position = target # set before adding so particles spawn in the right place
	get_tree().current_scene.add_child(fx)

	# Hit anything with a take_damage() method near the impact point
	var shape = SphereShape3D.new()
	shape.radius = HIT_RADIUS
	var params = PhysicsShapeQueryParameters3D.new()
	params.shape = shape
	params.transform = Transform3D(Basis(), target)
	params.collide_with_areas = true
	params.exclude = _exclude()
	var hits = []
	for result in get_world_3d().direct_space_state.intersect_shape(params, 16):
		var c = result.collider
		if c and c.has_method("take_damage") and not hits.has(c):
			c.take_damage(DAMAGE, target, forward)
			hits.append(c)

	cracked.emit(target, hits)


func _build_mesh():
	mesh.clear_surfaces()

	# Build a frame (tangent/normal/binormal) at each point along the curve.
	# Each normal is carried over from the previous one so the braid doesn't flip.
	var normals = []
	var binormals = []
	var last_normal = null
	for i in SEGMENTS + 1:
		var tangent = points[min(i + 1, SEGMENTS)] - points[max(i - 1, 0)]
		tangent = tangent.normalized() if tangent.length_squared() > 1e-8 else Vector3.FORWARD
		if last_normal == null:
			last_normal = tangent.cross(Vector3.UP)
			if last_normal.length_squared() < 1e-6:
				last_normal = tangent.cross(Vector3.RIGHT)
		var n = last_normal - tangent * last_normal.dot(tangent)
		n = n.normalized() if n.length_squared() > 1e-8 else last_normal.normalized()
		normals.append(n)
		binormals.append(tangent.cross(n))
		last_normal = n

	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, material)
	for k in STRANDS:
		var ring_pos = []
		var ring_nrm = []
		var ring_col = []
		for i in SEGMENTS + 1:
			var s = float(i) / SEGMENTS
			var n = normals[i]
			var b = binormals[i]
			var phi = k * TAU / STRANDS + s * TWIST
			var center = points[i] + (n * cos(phi) + b * sin(phi)) * BRAID_RADIUS * (1.0 - 0.6 * s)
			# Taper toward the tip, with knotty vein-like bulges
			var bulge = max(0.0, sin(s * BULGE_FREQ + k * 2.1 + seed_offset))
			var radius = STRAND_RADIUS * (1.0 - TIP_TAPER * s) * (1.0 + BULGE_AMOUNT * bulge * bulge)
			# Striated tendon colouring
			var stripe = 0.5 + 0.5 * sin(s * STRIPE_FREQ + k * 1.7)
			ring_col.append(WHIP_COLOR.darkened(0.15 + 0.3 * stripe * (1.0 - bulge * 0.5)))
			var pos_row = []
			var nrm_row = []
			for j in RING_SIDES:
				var a = j * TAU / RING_SIDES
				var dir = n * cos(a) + b * sin(a)
				pos_row.append(center + dir * radius)
				nrm_row.append(dir)
			ring_pos.append(pos_row)
			ring_nrm.append(nrm_row)

		for i in SEGMENTS:
			for j in RING_SIDES:
				var j2 = (j + 1) % RING_SIDES
				_vert(ring_pos[i][j], ring_nrm[i][j], ring_col[i])
				_vert(ring_pos[i + 1][j], ring_nrm[i + 1][j], ring_col[i + 1])
				_vert(ring_pos[i + 1][j2], ring_nrm[i + 1][j2], ring_col[i + 1])
				_vert(ring_pos[i][j], ring_nrm[i][j], ring_col[i])
				_vert(ring_pos[i + 1][j2], ring_nrm[i + 1][j2], ring_col[i + 1])
				_vert(ring_pos[i][j2], ring_nrm[i][j2], ring_col[i])
	mesh.surface_end()


func _vert(p, n, c):
	mesh.surface_set_normal(n)
	mesh.surface_set_color(c)
	mesh.surface_add_vertex(p)
