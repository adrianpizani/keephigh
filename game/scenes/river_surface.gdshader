shader_type canvas_item;

// Piel del agua. Cada vértice trae la velocidad real del campo (r, g) y la
// distancia a la costa (b); UV es la posición en el suelo. La textura viaja con
// esa velocidad, así que lo que se ve moverse es lo que empuja al bote.
uniform sampler2D noise : repeat_enable, filter_linear;
uniform float flow_time = 0.0;
uniform float top_speed = 120.0; // Velocidad que cabe en el color del vértice.
// Un solo tono claro y plano. El último número es la intensidad.
uniform vec4 mark : source_color = vec4(0.72, 0.90, 0.87, 0.26);
uniform float amount = 0.123; // Más alto, menos trazos.

// Cantidad de espuma: 0 la apaga.
uniform float foam_amount = 1.0;
// Relevo del dibujo de la corriente: 0, sólo marcas; 1, sólo espuma.
uniform float foam_shift : hint_range(0.0, 1.0) = 0.5;
// Cuánto se limpia la lengua: corriente profunda y rápida, sin obstáculos.
uniform float tongue_calm = 0.10;
// Cuánto se juntan las marcas en el borde de un reparo (la eddyline).
uniform float line_amount = 0.21;

// El agua lisa de una bajada: tono y cuánto oscurece.
uniform vec3 glide_tone : source_color = vec3(0.10, 0.35, 0.42);
uniform float glide_amount = 0.22;

const float TILE = 165.0; // Unidades de suelo que cubre la textura.
const float CYCLE = 1.3; // Segundos que un dibujo viaja antes de renovarse.

varying vec2 ground;
varying vec2 flow;
varying float shore;
varying vec4 struck; // Almohada, slide, fuerza de la corriente y si es la franja de una roca (1) o agua lisa (2).
varying vec4 line; // Distancia al borde, cuánto se nota y su dirección.

void vertex() {
	ground = UV;
	flow = (COLOR.rg * 2.0 - 1.0) * top_speed;
	shore = COLOR.b;
	line = CUSTOM0;
	struck = CUSTOM1;
}

// Promedia a lo largo de la corriente: rápido, vetas largas; lento, manchas.
float drawn_water(vec2 at, vec2 stretch, float tile) {
	float n = 0.0;
	for (int i = -4; i <= 4; i++) {
		n += texture(noise, (at + stretch * float(i)) / tile).r;
	}
	return n / 9.0 - 0.5;
}

void fragment() {
	bool rock_foam = struck.w > 0.5 && struck.w <= 1.5;
	// Bajo las olas, en la orilla y donde una roca no hace espuma, no queda nada para ver.
	if (rock_foam ? foam_amount * struck.x <= 0.03 || shore <= 0.0 : shore <= 0.0 && struck.w <= 0.5) {
		COLOR = vec4(0.0);
	} else {
		float edge = line.y * (1.0 - smoothstep(3.0, 13.0, abs(line.x)));
		// Sobre el borde chocan dos aguas: las marcas corren a lo largo de él.
		vec2 drift = mix(flow, line.zw * 48.0, edge);
		float speed = length(drift);
		float pace = smoothstep(8.0, 75.0, speed);
		vec2 stretch = drift * 0.13;
		float offset = texture(noise, ground / 2400.0).r * 0.5;
		float a = fract(flow_time / CYCLE + offset);
		float b = fract(a + 0.5);
		// Cada capa aparece y se va antes de deformarse; cuando una se renueva, no se ve.
		float wa = 1.0 - abs(a * 2.0 - 1.0);
		float wb = 1.0 - wa;
		float n = 0.0;
		if (!rock_foam) { // Junto a una roca no hay marcas: no hace falta leerlas.
			n = drawn_water(ground - drift * (a - 0.5) * CYCLE, stretch, TILE) * wa
				+ drawn_water(ground + vec2(137.0, 71.0) - drift * (b - 0.5) * CYCLE, stretch, TILE) * wb;
			n /= sqrt(wa * wa + wb * wb);
		}
		// En agua lenta casi no hay marcas; en la vena aparecen más y son finas.
		float limit = mix(amount + 0.19, amount, pace) - line_amount * edge - 0.26 * struck.x - 0.10 * struck.y;
		float feature = clamp(edge + struck.x + struck.y, 0.0, 1.0);
		float tongue = smoothstep(0.86, 1.0, struck.z) * (1.0 - feature);
		limit += tongue_calm * tongue;
		float inside = smoothstep(limit, limit + 0.02, n);
		// La almohada es el agua más batida: marcas juntas y casi blancas.
		vec3 tone = mix(mark.rgb, vec3(0.93, 0.98, 0.96), struck.x);
		float weight = mix(0.6, 1.0, pace) + 0.55 * edge + 1.9 * struck.x + 0.7 * struck.y;
		COLOR = vec4(tone, mark.a * inside * smoothstep(0.0, 0.06, shore) * weight * (1.0 - foam_shift));
		// Espuma: burbujas chicas y blancas que viajan con el agua. Se junta donde la
		// corriente encuentra algo, más cuanto más fuerte; suelta, va en grupos donde
		// estaban las marcas, y la lengua queda limpia.
		float power = mix(0.55, 1.0, smoothstep(0.55, 0.85, struck.z));
		float gathered = power * clamp(0.75 * edge + struck.x + 0.8 * struck.y, 0.0, 1.0);
		float loose = 1.1 * foam_shift * mix(0.7, 1.0, pace) * smoothstep(limit - 0.13, limit + 0.02, n) * (1.0 - tongue);
		float foam = foam_amount * max(gathered, loose);
		float grain = 62.0; // Tamaño de las burbujas.
		float dense = 0.0;
		if (struck.w > 0.5) { // Junto a una roca, sólo espuma.
			COLOR = vec4(0.96, 0.99, 0.98, 0.0);
			gathered = struck.x;
			// El final de la espuma de un hueco: en algunos lados llega lejos y en otros
			// se corta antes, y eso cambia de a poco mientras corre.
			vec2 slow = flow_time * vec2(0.045, 0.03);
			float reach = 0.7 * texture(noise, ground / 190.0 + slow).r;
			reach += 0.3 * (texture(noise, (ground - drift * (a - 0.5) * CYCLE) / 80.0).r * wa
				+ texture(noise, (ground + vec2(29.0, 53.0) - drift * (b - 0.5) * CYCLE) / 80.0).r * wb);
			gathered *= 1.0 - struck.y * smoothstep(0.62, 0.36, reach);
			foam = foam_amount * gathered;
			grain = 40.0;
			dense = 0.16 * smoothstep(0.1, 0.5, foam);
		}
		if (struck.w > 1.5) {
			// Las mismas manchas de la corriente, en oscuro: en el medio crecen hasta
			// juntarse y hacia los costados se achican y desaparecen.
			float reach = mix(0.30, -0.09, smoothstep(0.0, 1.0, struck.x));
			COLOR = vec4(glide_tone, glide_amount * smoothstep(reach, reach + 0.02, n));
			foam = 0.0;
		}
		if (foam > 0.03) {
			float bubbles = drawn_water(ground - drift * (a - 0.5) * CYCLE, stretch * 0.25, grain) * wa
				+ drawn_water(ground + vec2(31.0, 87.0) - drift * (b - 0.5) * CYCLE, stretch * 0.25, grain) * wb;
			bubbles /= sqrt(wa * wa + wb * wb);
			// Sin correr, el dibujo no se promedia y saldría lleno de puntos.
			float level = mix(0.40, 0.07, foam) - dense + 0.15 * (1.0 - smoothstep(4.0, 60.0, speed)) * (1.0 - smoothstep(0.1, 0.4, gathered));
			float white = smoothstep(level, level + 0.03, bubbles) * mix(0.6, 0.85, smoothstep(0.3, 0.7, foam)) * smoothstep(0.0, 0.06, shore);
			COLOR = mix(COLOR, vec4(0.96, 0.99, 0.98, 1.0), white);
		}
	}
}
