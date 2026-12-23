extends Node3D

@onready var player = $Player

func _on_path_timer_timeout():
	get_tree().call_group("enemies", "update_target_location", player.global_transform.origin)
