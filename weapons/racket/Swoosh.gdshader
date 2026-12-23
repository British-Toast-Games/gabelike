shader_type spatial;
render_mode unshaded, cull_disabled;
// The arc of air behind the racket, drawn on part of a ring that turns with the hand

uniform vec4 color : source_color;
uniform float trail = 0.2; // how far around the ring it reaches back (0.25 at most, a quarter turn)

void fragment() {
	float behind = (0.25 - UV.x) / trail; // 0 = front, 1 = end (the racket is a quarter of the way around)
	float across = UV.y * 2.0;            // 0 = top, 1 = bottom (a cylinder's side only uses half of UV.y)

	// Gets thinner and fainter towards the end
	float width = clamp(1.0 - behind, 0.0, 1.0);
	float shape = smoothstep(0.0, 0.15, across) * (1.0 - smoothstep(0.15, 0.2 + 0.8 * width, across));

	ALBEDO = color.rgb;
	ALPHA = color.a * shape * width * smoothstep(0.0, 0.04, behind);
}
