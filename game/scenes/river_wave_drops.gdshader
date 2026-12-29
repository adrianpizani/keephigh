shader_type canvas_item;

// Las gotas que saltan del filo de una ola que rompe. Cada una sale, sube y cae, y sólo
// si su ola estaba rompiendo cuando salió.
uniform sampler2D noise : repeat_enable, filter_linear;
uniform float flow_time = 0.0;
uniform float splash : hint_range(0.0, 1.0) = 0.9; // Cuántas saltan.
uniform float leap = 62.0; // Con qué fuerza salen hacia arriba.
uniform float size = 1.9;
uniform vec3 white : source_color = vec3(0.96, 0.99, 0.98);

const float FALL = 150.0;
const float LIFE = 0.95;

#include "res://scenes/river_wave.gdshaderinc"

varying vec2 corner;

void vertex() {
	float which = CUSTOM0.x;
	float u = CUSTOM0.y;
	float turn = flow_time / LIFE + CUSTOM1.y;
	float age = fract(turn) * LIFE;
	float born = flow_time - age;
	// Otro azar en cada salto.
	float luck = fract(CUSTOM1.z * 7.31 + floor(turn) * 0.618);
	float beat = beat_of(which, u, born);
	float strong = breaking(beat) * smoothstep(0.35, 0.9, COLOR.b);
	vec2 onward = vec2(cos(CUSTOM1.x), sin(CUSTOM1.x));
	vec2 across = vec2(-onward.y, onward.x);
	// Dónde estaba el filo cuando salió.
	float off = 0.07 * cos(beat) - 0.05 * sin(u * 3.1 + which * 2.3)
		- wander * (textureLod(noise, UV / 520.0 + born * vec2(0.021, -0.016), 0.0).r - 0.5);
	vec2 moved = onward * (off * CUSTOM0.w + (luck * 50.0 - 32.0) * age) + across * (CUSTOM1.w - 0.5) * 46.0 * age;
	float up = leap * (0.45 + 0.75 * fract(luck * 5.7)) * (0.6 + 0.4 * strong);
	float height = CUSTOM0.z * COLOR.b * (0.84 + 0.26 * sin(beat) - TROUGH) + 5.0 + up * age - 0.5 * FALL * age * age;
	float alive = step(1.0 - splash * strong, fract(luck * 3.3 + CUSTOM1.w)) * step(0.0, height);
	corner = COLOR.rg * 2.0 - 1.0;
	VERTEX += vec2((moved.x - moved.y) * 0.8660254, (moved.x + moved.y) * 0.5 - height);
	VERTEX += corner * size * (0.45 + COLOR.a * COLOR.a) * alive * (1.0 - 0.4 * age / LIFE);
}

void fragment() {
	COLOR = vec4(white, 0.95 * (1.0 - smoothstep(0.6, 1.0, length(corner))));
}
