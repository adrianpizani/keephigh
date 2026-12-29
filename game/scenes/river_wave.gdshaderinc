// La forma viva de las olas, para el agua (`river_wave.gdshader`) y su espuma
// (`river_wave_foam.gdshader`). Necesita `noise` y `flow_time` ya declarados.
uniform float boils = 10.0; // Alto de los bultos que atraviesan la ola.
uniform float teeth = 9.0; // Lo quebrado del filo.
uniform float wander = 0.30; // Cuánto se tuercen las crestas, en largos de ola.
uniform float chop = 13.0; // Alto de las olitas de alrededor.

const float SWELL_CYCLE = 1.3;
const float PACE = 2.1; // Igual que en `river_wave.gd`.
const float TROUGH = 0.35;

// Ruido que viaja con el agua y se renueva antes de deformarse.
float carried(vec2 at, vec2 speed, float tile) {
	float a = fract(flow_time / SWELL_CYCLE);
	float b = fract(a + 0.5);
	float wa = 1.0 - abs(a * 2.0 - 1.0);
	return textureLod(noise, (at - speed * (a - 0.5) * SWELL_CYCLE) / tile, 0.0).r * wa
		+ textureLod(noise, (at + vec2(137.0, 71.0) - speed * (b - 0.5) * SWELL_CYCLE) / tile, 0.0).r * (1.0 - wa) - 0.5;
}

// En qué momento está cada ola: crece, rompe, cae y vuelve a empezar.
float beat_of(float which, float u, float when) {
	return when * PACE * (1.0 + 0.13 * sin(which * 5.0)) + which * 2.4 + 1.1 * sin(u * 2.0 + which);
}

float breaking(float beat) {
	return smoothstep(-0.5, 0.8, sin(beat - 0.8));
}

// La espuma que deja la última ola que rompió río arriba de este punto: se la lleva el
// agua y se va gastando. Devuelve cuánta queda y cuánto se alejó, de 0 a 1.
vec2 washed(vec2 at, float along, float u) {
	along += wander * (textureLod(noise, at / 520.0 + flow_time * vec2(0.021, -0.016), 0.0).r - 0.5) - 0.2 * u * u;
	float past = fract(along);
	return vec2(breaking(beat_of(floor(along), u, flow_time) - past * 1.5) * (1.0 - 0.55 * past), past);
}

// La misma cuenta que `form`, en `river_wave.gd`, con el contorno torcido. Devuelve la
// cresta, de qué lado está (negativo, río arriba) y cuánto rompe.
vec3 shape(vec2 at, float along, float u) {
	along += wander * (textureLod(noise, at / 520.0 + flow_time * vec2(0.021, -0.016), 0.0).r - 0.5);
	along -= 0.2 * u * u;
	float which = floor(along + 0.5);
	float beat = beat_of(which, u, flow_time);
	float from = along - which + 0.05 * sin(u * 3.1 + which * 2.3) - 0.07 * cos(beat);
	float top = pow(max(0.0, 1.0 - 2.0 * abs(from)), 1.35) * (0.84 + 0.26 * sin(beat));
	// Rompe cuando llega arriba, y la espuma dura mientras cae.
	return vec3(top, from, breaking(beat));
}

// Altura del agua: `much`, cuánta ola hay; `loose`, cuántas olitas.
float rise(vec2 at, vec2 speed, float along, float u, float tall, float much, float loose) {
	float top = shape(at, along, u).x;
	float wave = tall * (top - TROUGH) + boils * carried(at, speed, 260.0) * (0.45 + 0.55 * top)
		+ teeth * carried(at + 50.0, speed * 0.6, 105.0) * top * top;
	// Pocas, en manchones que cambian, y atravesadas a la corriente.
	vec2 onward = speed / max(length(speed), 1.0);
	vec2 across = vec2(-onward.y, onward.x);
	vec2 lying = onward * dot(at, onward) + across * dot(at, across) * 0.4;
	float small = carried(lying + 210.0, onward * 22.0, 190.0);
	small *= smoothstep(0.42, 0.68, textureLod(noise, at / 640.0 + flow_time * vec2(0.03, 0.022), 0.0).r);
	return wave * much + chop * loose * (1.0 - much) * max(small, 0.0) * (0.6 + 2.0 * max(small, 0.0));
}
