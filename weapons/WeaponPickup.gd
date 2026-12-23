extends Area3D
# A weapon hovering above the ground. Walking into it swaps it for the weapon
# you're holding. Only detects the player (see Collision Mask).

# Name of the weapon under the player's camera, and of its model under Models
var weapon = "Racket"

func _on_body_entered(player):
	get_node("Models/" + weapon).hide()
	weapon = player.equip(weapon)
	get_node("Models/" + weapon).show()
