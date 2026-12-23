extends RefCounted

# Qué se reproduce en cada instancia del personaje. La física decide la
# instancia (river_hull.gd); acá sólo se elige cómo se ve.
#   animation: nombre dentro de craft.glb, sin el sufijo «-loop».
#   fade: segundos de mezcla al entrar.
#   phase: variable del casco, en radianes, que marca el ritmo. Una vuelta (TAU)
#     es un ciclo completo. Vacío: la animación corre con su propio tiempo.
const TABLE := {
	&"deriva": {"animation": &"Deriva", "fade": 0.35, "phase": &""},
	&"remando": {"animation": &"Remada", "fade": 0.2, "phase": &"stroke_phase"},
	# La hoja barre del lado contrario al giro.
	&"girando_izquierda": {"animation": &"BarridoDerecho", "fade": 0.2, "phase": &""},
	&"girando_derecha": {"animation": &"BarridoIzquierdo", "fade": 0.2, "phase": &""},
}
