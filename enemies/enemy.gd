extends CharacterBody3D

@onready var nav_agent = $NavigationAgent3D
@onready var animation = $AnimationPlayer

const DeathEffect = preload("res://enemies/enemy_death.tscn")

var SPEED = 3.0
var health = 5

func _physics_process(delta):
	var current_location = global_transform.origin
	var next_location = nav_agent.get_next_path_position()
	var new_velocity = (next_location - current_location).normalized() * SPEED
	
	nav_agent.velocity = new_velocity

# knockback is the velocity the hit gives the enemy. move_toward() in velocity_computed
# below slows it back to walking speed.
func take_damage(amount, knockback):
	health -= amount
	velocity = knockback
	animation.play("hit")
	if health <= 0:
		var effect = DeathEffect.instantiate()
		effect.position = $MeshInstance3D.global_position
		get_parent().add_child(effect)
		queue_free()

func update_target_location(target_location):
	nav_agent.target_position = target_location


func _on_navigation_agent_3d_target_reached() -> void:
	print("in range")


func _on_navigation_agent_3d_velocity_computed(safe_velocity: Vector3) -> void:
	velocity = velocity.move_toward(safe_velocity, .25)
	move_and_slide()
