// La espuma con volumen, para los huecos (`river_foam.gdshader`) y las olas
// (`river_wave_foam.gdshader`).
// Una capa del colchón: se ve donde la espuma llega a esa altura. La altura sale
// del mismo ruido que mueve las manchas del agua, así que los bultos crecen, se
// juntan y se corren con ella. Tonos planos, como las rocas.
uniform sampler2D noise : repeat_enable, filter_linear;
uniform float flow_time = 0.0;
uniform float top_speed = 120.0;
uniform vec3 lit : source_color = vec3(0.96, 0.99, 0.98);
uniform vec3 middle : source_color = vec3(0.84, 0.93, 0.92);
uniform vec3 shade : source_color = vec3(0.70, 0.85, 0.85);
uniform float lumps = 1.3; // Cuánto se despegan los bultos.
uniform float churn = 0.8; // Cuánto se revuelve donde pega la caída.
uniform float surge = 0.9; // Cuánto sube y baja el colchón entero, a borbotones.
uniform float fray = 6.5; // Cuánto se deshace el borde en burbujas chicas.
uniform float spray : hint_range(0.0, 1.0) = 0.5; // Cuántas gotas saltan donde pega la caída.
// En la copia que tapa al kayak: altura de la cubierta y dónde está en pantalla.
uniform float deck = 0.0;
uniform vec2 boat = vec2(0.0);

const float TILE = 115.0; // Tamaño de los bultos.
const float CYCLE = 0.9; // Más corto que el del agua: la espuma se renueva antes.

varying vec2 ground;
varying vec2 flow;
varying vec4 layer;
varying vec2 place;
varying float pace; // 1, tan rápida como un hueco; menos, se renueva más despacio.
varying float rim; // 0 en el colchón; 1 donde termina la malla.

float bulk(float body, vec2 at, float a, float b, float wa) {
	float wb = 1.0 - wa;
	float n = (texture(noise, (at - flow * (a - 0.5) * CYCLE / pace) / TILE).r - 0.5) * wa
		+ (texture(noise, (at + vec2(31.0, 87.0) - flow * (b - 0.5) * CYCLE / pace) / TILE).r - 0.5) * wb;
	float small = (texture(noise, (at - flow * (a - 0.5) * CYCLE / pace) / (TILE * 0.36)).g - 0.5) * wa
		+ (texture(noise, (at + vec2(57.0, 13.0) - flow * (b - 0.5) * CYCLE / pace) / (TILE * 0.36)).r - 0.5) * wb;
	n += small * churn * layer.w;
	body *= 1.0 + surge * (texture(noise, at / 420.0 + flow_time * pace * vec2(0.09, 0.05)).r - 0.5);
	n -= 0.8 * max(n, 0.0) * max(n, 0.0); // Lomos redondos, no picos.
	// Donde el colchón es bajo mandan los bultos: el borde queda desparejo.
	return body * 0.9 + lumps * n / sqrt(wa * wa + wb * wb) * sqrt(max(body, 0.0) * 12.0);
}

// Grano chico, que viaja con la espuma.
float grain(vec2 at, float size, float a, float b, float wa) {
	float wb = 1.0 - wa;
	return ((texture(noise, (at - flow * (a - 0.5) * CYCLE / pace) / size).r - 0.5) * wa
		+ (texture(noise, (at + vec2(43.0, 19.0) - flow * (b - 0.5) * CYCLE / pace) / size).r - 0.5) * wb) / sqrt(wa * wa + wb * wb);
}

// El color de una capa en este punto; transparente donde no llega.
vec4 cushion() {
	if (deck > 0.0) {
		// Una capa tapa el casco si pasa la cubierta; al kayakista, sólo si está
		// más cerca de la cámara que él.
		float ahead = place.y + layer.y - boat.y;
		float nearer = 6.0 - 2.0 * max(abs(place.x - boat.x) - 7.0, 0.0);
		if (layer.y < deck || ahead < nearer) {
			return vec4(0.0);
		}
	}
	// Hasta acá no llega ni el bulto más alto ni una gota: se sabe sin leer el ruido.
	float most = max(layer.x, 0.0) * (1.0 + 0.5 * surge);
	if (layer.y > most * 0.9 + lumps * 0.45 * sqrt(most * 12.0) + 7.0) {
		return vec4(0.0);
	}
	float a = fract(flow_time * pace / CYCLE);
	float b = fract(a + 0.5);
	float wa = 1.0 - abs(a * 2.0 - 1.0);
	float tall = bulk(layer.x, ground, a, b, wa);
	// El borde deshecho sube menos que las gotas, y ninguna pasa de acá.
	if (layer.y - tall >= 7.0) {
		return vec4(0.0);
	}
	// Donde la espuma es baja se abre en burbujas; más afuera quedan sueltas.
	float bits = 0.6 * grain(ground, 34.0, a, b, wa) + 0.6 * grain(ground, 17.0, a, b, wa);
	float ragged = tall + fray * bits * (1.0 - smoothstep(3.0, 9.0, tall)) - 5.0 * rim;
	float solid = smoothstep(0.5, 1.5, ragged - layer.y);
	// Gotas en el aire, hasta un poco más arriba del colchón.
	float above = layer.y - tall;
	float drop = grain(ground + layer.y * vec2(9.0, 5.0), 15.0, a, b, wa);
	float level = mix(0.5, 0.26, spray * layer.w) + 0.02 * max(above, 0.0);
	float flying = layer.w > 0.05 && above > 0.0 && above < 7.0 ? smoothstep(level, level + 0.04, drop) : 0.0;
	if (max(solid, flying) < 0.05) {
		return vec4(0.0);
	}
	// La luz viene de arriba de la pantalla, como en las rocas.
	float slope = tall - bulk(layer.x + layer.z, ground + vec2(-4.0, -4.0), a, b, wa);
	vec3 tone = slope > -1.9 ? lit : (slope > -3.0 ? middle : shade);
	return solid > flying ? vec4(tone, solid) : vec4(lit, flying * 0.9);
}
