shader_type spatial;
render_mode cull_disabled, specular_disabled;

// Lo que queda bajo la superficie (altura 0) no se dibuja: la hoja se hunde.
uniform vec4 tint : source_color = vec4(1.0);

void fragment() {
	if ((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).y < 0.0) {
		discard;
	}
	ALBEDO = tint.rgb;
	ROUGHNESS = 1.0;
}
