shader_type canvas_item;

// La arena que se alcanza a ver en la franja somera. UV es la posición en el suelo;
// COLOR.r, cuánto falta para el borde de la franja (0, la orilla; 1, lo hondo), y
// COLOR.g, su ancho. Las piedras las arma `river_shoal.gd`.
uniform float clarity = 1.0; // `water_clarity`, en `river_view.gd`.
uniform float sight = 0.32; // Cuánto se ve junto a la orilla.
uniform vec3 sand : source_color = vec3(0.53, 0.58, 0.46);

varying vec2 ground;
varying float out_there;
varying float wide;

void vertex() {
	ground = UV;
	out_there = COLOR.r;
	wide = COLOR.g;
}

float chance(vec2 cell) {
	vec3 p = fract(cell.xyx * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

// Bancos: en unos lados la arena llega más adentro que en otros.
float banks(vec2 at) {
	vec2 cell = floor(at);
	vec2 t = smoothstep(0.0, 1.0, fract(at));
	return mix(mix(chance(cell), chance(cell + vec2(1.0, 0.0)), t.x),
		mix(chance(cell + vec2(0.0, 1.0)), chance(cell + vec2(1.0, 1.0)), t.x), t.y);
}

void fragment() {
	float reach = out_there + 0.55 * (banks(ground / 80.0) - 0.5);
	COLOR = vec4(sand, clarity * sight * smoothstep(0.03, 0.18, wide)
		* (1.0 - smoothstep(0.0, 0.95, reach)) * (1.0 - smoothstep(0.8, 1.2, out_there)));
}
