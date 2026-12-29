shader_type canvas_item;

// La espuma de una ola que rompe: la misma de los huecos, apoyada sobre la ola viva. Nace
// en el filo, rueda río arriba por la cara clara y se deshace mientras la ola cae.
#include "res://scenes/river_foam.gdshaderinc"
#include "res://scenes/river_wave.gdshaderinc"

uniform float thick = 15.0; // Alto de la espuma en la ola más empinada.
uniform float roll = 34.0; // Con qué rapidez rueda.

float cover(vec3 form) {
	// Al romper baja de a poco por la cara; adelante apenas pasa el filo.
	float down = mix(0.10, 0.36, form.z);
	return form.z * smoothstep(-down, -down * 0.25, form.y) * (1.0 - smoothstep(0.015, 0.09, form.y));
}

void vertex() {
	vec2 onward = vec2(cos(CUSTOM1.x), sin(CUSTOM1.x));
	vec2 across = vec2(-onward.y, onward.x);
	vec2 speed = (COLOR.rg * 2.0 - 1.0) * top_speed;
	float body = COLOR.b;
	// Las olas tendidas casi no llevan espuma.
	float most = thick * smoothstep(0.075, 0.2, CUSTOM0.z * body / CUSTOM0.w);
	vec3 form = shape(UV, CUSTOM0.x, CUSTOM0.y);
	float here = most * cover(form);
	vec2 to_light = vec2(-4.0);
	float beyond = most * cover(shape(UV + to_light, CUSTOM0.x + dot(to_light, onward) / CUSTOM0.w, CUSTOM0.y + dot(to_light, across) / CUSTOM1.y));
	float height = COLOR.a * thick * 1.3;
	ground = UV;
	flow = -onward * roll;
	layer = vec4(here, height, beyond - here, here / thick * smoothstep(-0.2, -0.02, form.y));
	rim = 1.0 - smoothstep(0.0, 1.5, here);
	VERTEX.y -= rise(UV, speed, CUSTOM0.x, CUSTOM0.y, CUSTOM0.z, body, 0.0) + height;
	place = VERTEX;
	pace = 1.0;
}

void fragment() {
	COLOR = cushion();
}
