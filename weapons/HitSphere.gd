extends ShapeCast3D
# The area a weapon can hurt. Used by every weapon.

# Damages every enemy inside the sphere. Returns true if there were any.
func hurt_enemies(damage):
	var hit_any = false
	force_shapecast_update()
	for i in get_collision_count():
		var body = get_collider(i)
		if body.is_in_group("enemies"):
			body.take_damage(damage)
			hit_any = true
	return hit_any
