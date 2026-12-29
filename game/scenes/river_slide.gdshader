shader_type canvas_item;

// El agua lisa del slide (`river_slide.gd`): deja ver la roca mojada debajo. El volumen lo
// dan el espesor, la luz y el filo; las vetas corren desde el vértice hacia los dos lados.
uniform sampler2D noise : repeat_enable, filter_linear;
uniform float flow_time = 0.0;
uniform vec3 thin : source_color = vec3(0.40, 0.69, 0.68);
uniform vec3 thick : source_color = vec3(0.09, 0.33, 0.38);
uniform vec3 shine : source_color = vec3(0.80, 0.95, 0.91);
uniform vec3 wet : source_color = vec3(0.13, 0.20, 0.21);
uniform float cover : hint_range(0.0, 1.0) = 0.72; // Cuánto tapa la roca donde es más gruesa.
uniform float veins : hint_range(0.0, 1.0) = 0.45;
uniform float pace = 62.0; // Con qué rapidez corren las vetas.
uniform float breath = 0.28; // Cuánto sube y baja el filo.

varying float along;
varying float rise; // 0 en el agua, 1 en el filo; más allá, roca mojada.
varying float far;
varying float light;

void vertex() {
	along = CUSTOM0.x;
	rise = CUSTOM0.y;
	far = CUSTOM0.z;
	light = CUSTOM0.w;
	float swell = texture(noise, vec2(abs(along) - flow_time * 30.0, UV.x + step(0.0, along) * 90.0) / 210.0).r - 0.5;
	VERTEX.y -= CUSTOM1.x * breath * 2.0 * swell * smoothstep(0.1, 1.0, rise);
}

void fragment() {
	float lip = min(rise, 1.0);
	float side = step(0.0, along) * 61.0;
	vec2 at = vec2(abs(along) - flow_time * pace, lip * 34.0 + side);
	float vein = texture(noise, at / vec2(260.0, 110.0)).r - 0.5 + 0.5 * (texture(noise, at / vec2(130.0, 60.0) + 0.37).r - 0.5);
	float end = 1.0 - smoothstep(0.7, 1.0, far);
	if (rise > 1.001) {
		// Por donde el agua ya pasó, la piedra queda oscura.
		COLOR = vec4(wet, 0.34 * (1.0 - smoothstep(1.0, 1.12, rise)) * end);
	} else {
		// Más gruesa hacia el pie y en el vértice.
		float deep = smoothstep(1.0, 0.35, lip) * mix(1.0, 0.55, far);
		vec3 tone = mix(thin, thick, clamp(deep * 0.85 - (light - 0.5) * 0.9, 0.0, 1.0));
		tone = mix(tone, shine, veins * smoothstep(0.10, 0.22, vein) * mix(0.6, 1.0, light));
		tone = mix(tone, thick, veins * 0.6 * smoothstep(0.10, 0.24, -vein));
		float body = mix(0.55, 1.0, deep) * cover;
		// El filo redondeado agarra la luz.
		float edge = smoothstep(0.80, 0.93, lip) * (1.0 - smoothstep(0.97, 1.0, lip));
		tone = mix(tone, shine, edge * 0.75);
		body = max(body, edge * 0.7);
		COLOR = vec4(tone, body * smoothstep(0.0, 0.3, lip) * end);
	}
}
