shader_type canvas_item;

// Las olas (`river_wave.gd`). La malla trae el lugar; la altura se calcula acá en cada
// cuadro: la ola se arma, rompe y se rehace, y la atraviesan bultos de agua que viajan
// con la corriente. UV es la posición en el suelo.
uniform sampler2D noise : repeat_enable, filter_linear;
uniform float flow_time = 0.0;
uniform float top_speed = 165.0;
uniform vec3 water : source_color = vec3(0.275, 0.537, 0.553);
uniform vec3 light : source_color = vec3(0.52, 0.76, 0.73);
uniform vec3 deep : source_color = vec3(0.15, 0.38, 0.43);
uniform vec3 white : source_color = vec3(0.94, 0.98, 0.97);
uniform float trails : hint_range(0.0, 1.0) = 0.6; // Cuántas estelas blancas quedan alrededor.
uniform float ripples = 0.6; // Cuánto se nota el agua fina que corre por encima.

const float CYCLE = 1.3;

varying vec2 ground;
varying vec2 flow;
varying vec2 slope; // Cuánto sube hacia cada eje del suelo.
varying float body; // Cuánta ola hay, de 0 a 1.
varying float crest; // Alrededor de 1 en el filo, 0 en el valle.
varying float around; // Cuántas olitas sueltas.
varying float wash; // Cuánta espuma pasó por acá.
varying float worn; // Cuánto se alejó de la ola que la dejó.

#include "res://scenes/river_wave.gdshaderinc"

void vertex() {
	ground = UV;
	flow = (COLOR.rg * 2.0 - 1.0) * top_speed;
	body = COLOR.b;
	around = COLOR.a;
	vec2 onward = vec2(cos(CUSTOM1.x), sin(CUSTOM1.x));
	vec2 across = vec2(-onward.y, onward.x);
	const float NUDGE = 4.0;
	float here = rise(UV, flow, CUSTOM0.x, CUSTOM0.y, CUSTOM0.z, body, around);
	float ahead = rise(UV + onward * NUDGE, flow, CUSTOM0.x + NUDGE / CUSTOM0.w, CUSTOM0.y, CUSTOM0.z, body + CUSTOM1.z * NUDGE, around);
	float beside = rise(UV + across * NUDGE, flow, CUSTOM0.x, CUSTOM0.y + NUDGE / CUSTOM1.y, CUSTOM0.z, body + CUSTOM1.w * NUDGE, around);
	slope = (onward * (ahead - here) + across * (beside - here)) / NUDGE;
	crest = shape(UV, CUSTOM0.x, CUSTOM0.y).x;
	vec2 left = washed(UV, CUSTOM0.x, CUSTOM0.y);
	worn = left.y;
	wash = left.x * max(body, around * smoothstep(1.7, 0.7, abs(CUSTOM0.y)));
	VERTEX.y -= here;
}

float streaks(vec2 at, vec2 stretch, float tile) {
	float n = 0.0;
	for (int i = -3; i <= 3; i++) {
		n += texture(noise, (at + stretch * float(i)) / tile).r;
	}
	return n / 7.0 - 0.5;
}

float running(float start, vec2 shift, float stretch, float tile) {
	float a = fract(flow_time / CYCLE + start);
	float b = fract(a + 0.5);
	float wa = 1.0 - abs(a * 2.0 - 1.0);
	float wb = 1.0 - wa;
	float n = streaks(ground + shift - flow * (a - 0.5) * CYCLE, flow * stretch, tile) * wa
		+ streaks(ground + shift + vec2(137.0, 71.0) - flow * (b - 0.5) * CYCLE, flow * stretch, tile) * wb;
	return n / sqrt(wa * wa + wb * wb);
}

void fragment() {
	float start = texture(noise, ground / 2400.0).r * 0.5;
	float wrinkle = running(start, vec2(0.0), 0.05, 95.0);
	// El borde no es una línea: se come de a manchas que corren con el agua.
	float reach = clamp(body + (wrinkle * 0.9 + (texture(noise, ground / 260.0 + flow_time * 0.02).r - 0.5) * 0.5) * (1.0 - body), 0.0, 1.0);
	float whole = smoothstep(0.02, 0.42, reach) * smoothstep(0.0, 0.08, body);
	// La luz viene de arriba de la pantalla: la cara que sube queda clara y la que mira
	// a la cámara, honda. Hacia los costados el contraste se pierde en el río.
	float lit = clamp((slope.x + slope.y) * 1.4 + wrinkle * ripples * whole, -1.0, 1.0);
	float strong = mix(0.75, 1.0, whole);
	vec3 tone = mix(water, light, 0.6 * strong * smoothstep(0.05, 0.75, lit));
	tone = mix(tone, deep, 0.75 * strong * smoothstep(0.05, 0.85, -lit));
	// Cerca del filo el agua es delgada y deja pasar la luz.
	tone = mix(tone, light, 0.45 * whole * smoothstep(0.55, 1.0, crest));
	// De las olitas sueltas se ven sólo las caras; entre una y otra sigue el río.
	float small = around * smoothstep(0.08, 0.45, abs(lit)) * 0.7;
	float seen = max(whole, small);
	// Estelas: hilos de espuma que se lleva el agua, cortados en tramos.
	// Leen mucho ruido: cada paso se calcula sólo si el anterior dejó algo para ver.
	float streak = 0.0;
	if (wash * trails >= 0.02) {
		float patchy = running(start, vec2(210.0, 95.0), 0.03, 330.0) + 0.5;
		float amount = wash * trails * smoothstep(0.35, 0.65, patchy + wash * 0.15);
		if (amount >= 0.02) {
			float thread = 1.0 - abs(running(start, vec2(61.0, 17.0), 0.12, 100.0)) * 9.0;
			float veil = smoothstep(0.9 - amount * 1.5, 1.4 - amount * 1.5, thread);
			float line = smoothstep(1.0 - amount * 0.8, 1.08 - amount * 0.8, thread);
			if (line > 0.0) {
				line *= smoothstep(-0.03, 0.05, running(start, vec2(320.0, 40.0), 0.03, 42.0));
			}
			streak = max(veil * 0.22, line * mix(0.85, 0.5, worn));
		}
	}
	float total = max(seen, streak);
	// Sale blanca de la ola y se va mezclando con el agua.
	vec3 froth = mix(white, light, 0.12 + 0.6 * smoothstep(0.05, 0.75, worn));
	COLOR = vec4(mix(tone, froth, streak / max(total, 0.001)), total);
}
