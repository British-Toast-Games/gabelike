extends CharacterBody3D

var speed
const WALK_SPEED = 5.0
const SPRINT_SPEED = 8.0
const JUMP_VELOCITY = 4.5
const SENSITIVITY = 0.003

# Head bob vars
const BOB_FREQ = 2.0
const BOB_AMP = 0.08
var t_bob = 0.0

# FOV vars
const BASE_FOV = 75.0
const FOV_CHANGE = 1.5

var gravity = 9.8

# Attack vars
const ATTACK_INTERVAL = 0.24 # seconds between swings while holding attack
var attack_timer = 0.0
var next_whip = 0            # 0 = left, 1 = right

# Camera shake vars
const SHAKE_AMOUNT = 0.05    # how far the camera jolts when a whip cracks
const SHAKE_TIME = 0.12      # how long the shake lasts
var shake = 0.0

@onready var head = $Head
@onready var camera = $Head/Camera3D
@onready var whips = [$Head/Camera3D/WhipLeft, $Head/Camera3D/WhipRight]

func _ready():
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	for whip in whips:
		whip.cracked.connect(_on_whip_cracked)

func _unhandled_input(event):
	if event is InputEventMouseMotion:
		head.rotate_y(-event.relative.x * SENSITIVITY)
		camera.rotate_x(-event.relative.y * SENSITIVITY)
		camera.rotation.x = clamp(camera.rotation.x, deg_to_rad(-40), deg_to_rad(60))

func _physics_process(delta):
	if not is_on_floor():
		velocity.y -= gravity * delta
	
	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = JUMP_VELOCITY
	
	# Hold attack to auto-swing, alternating hands
	attack_timer -= delta
	if Input.is_action_pressed("attack") and attack_timer <= 0.0 and whips[next_whip].strike():
		next_whip = 1 - next_whip
		attack_timer = ATTACK_INTERVAL
	
	if Input.is_action_pressed("sprint"):
		speed = SPRINT_SPEED
	else:
		speed = WALK_SPEED
	
	var input_dir = Input.get_vector("left", "right", "up", "down")
	var direction = (head.transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
	if is_on_floor():
		if direction:
			velocity.x = direction.x * speed
			velocity.z = direction.z * speed
		else:
			velocity.x = lerp(velocity.x, direction.x * speed, delta * 7.0)
			velocity.z = lerp(velocity.z, direction.z * speed, delta * 7.0)
	else:
		velocity.x = lerp(velocity.x, direction.x * speed, delta * 3.0)
		velocity.z = lerp(velocity.z, direction.z * speed, delta * 3.0)
	
	# Head bob
	t_bob += delta * velocity.length() * float(is_on_floor())

	# Camera shake (added on top of the head bob)
	shake = move_toward(shake, 0.0, SHAKE_AMOUNT / SHAKE_TIME * delta)
	var shake_offset = Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake
	camera.transform.origin = _headbob(t_bob) + shake_offset
	
	# FOV
	var velocity_clamped = clamp(velocity.length(), 0.5, SPRINT_SPEED * 2)
	var target_fov = BASE_FOV + FOV_CHANGE * velocity_clamped
	camera.fov = lerp(camera.fov, target_fov, delta * 8.0)
	
	move_and_slide()

func _on_whip_cracked(_position, _hits):
	shake = SHAKE_AMOUNT

func _headbob(time) -> Vector3:
	var pos = Vector3.ZERO
	pos.y = sin(time * BOB_FREQ) * BOB_AMP
	pos.x = cos(time * BOB_FREQ / 2) * BOB_AMP
	return pos
	
