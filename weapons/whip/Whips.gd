extends Node3D
# The player's pair of whips. Swings them one at a time, switching hands.

const ATTACK_INTERVAL = 0.24 # seconds between swings while holding attack
var attack_timer = 0.0
var next_whip = 0            # 0 = left, 1 = right

@onready var whips = [$WhipLeft, $WhipRight]

func _physics_process(delta):
	attack_timer -= delta

func attack():
	if attack_timer <= 0.0 and whips[next_whip].strike():
		next_whip = 1 - next_whip
		attack_timer = ATTACK_INTERVAL
