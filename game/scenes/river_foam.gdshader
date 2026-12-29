shader_type canvas_item;

// El colchón de los huecos. La forma la trae la malla (`river_foam.gd`).
#include "res://scenes/river_foam.gdshaderinc"

void vertex() {
	ground = UV;
	flow = (COLOR.rg * 2.0 - 1.0) * top_speed;
	layer = CUSTOM0;
	place = VERTEX;
	rim = COLOR.b;
	pace = COLOR.a < 0.9 ? 0.55 : 1.0;
}

void fragment() {
	COLOR = cushion();
}
