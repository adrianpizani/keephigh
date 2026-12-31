shader_type spatial;
render_mode cull_disabled, specular_disabled;

// Lo que queda bajo la superficie no se dibuja: la hoja se hunde. El plano del
// agua se inclina con el casco cuando éste sube o baja por un relieve.
uniform vec3 water_up = vec3(0.0, 1.0, 0.0);
uniform float under = 0.0; // Cuánto se adivina lo hundido: 0, nada.
uniform vec3 water : source_color = vec3(0.26, 0.52, 0.54);
uniform vec4 tint : source_color = vec4(1.0);

const float REACH = 30.0;

void fragment() {
	float depth = -dot((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, water_up);
	ALBEDO = tint.rgb;
	if (depth > 0.0) {
		// Más hondo, más parecido al agua; al final se pierde del todo.
		float seen = under * (1.0 - smoothstep(0.0, REACH, depth));
		if (seen < 0.04) {
			discard;
		}
		ALBEDO = vec3(0.0);
		EMISSION = mix(water, tint.rgb, 0.6 * seen);
	}
	ROUGHNESS = 1.0;
}
