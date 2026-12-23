extends ShapeCast3D
# The area a weapon can hurt. Used by every weapon.

# Damages every enemy inside the sphere and knocks them back in the direction the
# player is facing. Returns true if there were any.
func hurt_enemies(damage, knockback):
	var hit_any = false
	var direction = -global_basis.z
	direction.y = 0 # don't push enemies up or into the ground
	direction = direction.normalized()

	force_shapecast_update()
	for i in get_collision_count():
		var body = get_collider(i)
		if body.is_in_group("enemies"):
			body.take_damage(damage, direction * knockback)
			hit_any = true
	return hit_any
