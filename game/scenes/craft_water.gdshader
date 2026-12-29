shader_type spatial;
render_mode cull_disabled, specular_disabled;

// Lo que queda bajo la superficie no se dibuja: la hoja se hunde. El plano del
// agua se inclina con el casco cuando éste sube o baja por un relieve.
uniform vec3 water_up = vec3(0.0, 1.0, 0.0);
uniform vec4 tint : source_color = vec4(1.0);

void fragment() {
	if (dot((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, water_up) < 0.0) {
		discard;
	}
	ALBEDO = tint.rgb;
	ROUGHNESS = 1.0;
}
