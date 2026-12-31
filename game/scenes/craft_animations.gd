extends RefCounted

# Qué se reproduce en cada instancia del personaje. La física decide la
# instancia (river_hull.gd); acá sólo se elige cómo se ve.
#   animation: nombre dentro de craft.glb, sin el sufijo «-loop».
#   fade: segundos de mezcla al entrar.
#   phase: variable del casco, en radianes, que marca el ritmo. Una vuelta (TAU)
#     es un ciclo completo. Vacío: la animación corre con su propio tiempo.
#   once: ocurre una sola vez; termina cuando la física pasa a otra instancia.
const TABLE := {
	&"deriva": {"animation": &"Deriva", "fade": 0.35, "phase": &""},
	&"remando": {"animation": &"Remada", "fade": 0.2, "phase": &"stroke_phase"},
	# La hoja barre del lado contrario al giro.
	&"girando_izquierda": {"animation": &"BarridoDerecho", "fade": 0.2, "phase": &""},
	&"girando_derecha": {"animation": &"BarridoIzquierdo", "fade": 0.2, "phase": &""},
	&"apoyo_izquierda": {"animation": &"ApoyoIzquierdo", "fade": 0.18, "phase": &""},
	&"apoyo_derecha": {"animation": &"ApoyoDerecho", "fade": 0.18, "phase": &""},
	&"apoyo_alto_izquierda": {"animation": &"ApoyoAltoIzquierdo", "fade": 0.18, "phase": &""},
	&"apoyo_alto_derecha": {"animation": &"ApoyoAltoDerecho", "fade": 0.18, "phase": &""},
	&"desequilibrio": {"animation": &"Desequilibrio", "fade": 0.25, "phase": &"capsize_phase"},
	&"vuelco_izquierda": {"animation": &"VuelcoIzquierdo", "fade": 0.12, "phase": &"capsize_phase", "once": true},
	&"vuelco_derecha": {"animation": &"VuelcoDerecho", "fade": 0.12, "phase": &"capsize_phase", "once": true},
	&"volcado": {"animation": &"Volcado", "fade": 0.2, "phase": &""},
	# El lado del roll es por donde sale.
	&"roll_izquierda": {"animation": &"RollIzquierdo", "fade": 0.2, "phase": &"capsize_phase", "once": true},
	&"roll_derecha": {"animation": &"RollDerecho", "fade": 0.2, "phase": &"capsize_phase", "once": true},
	&"roll_fallido_izquierda": {"animation": &"RollFallidoIzquierdo", "fade": 0.2, "phase": &"capsize_phase", "once": true},
	&"roll_fallido_derecha": {"animation": &"RollFallidoDerecho", "fade": 0.2, "phase": &"capsize_phase", "once": true},
	&"saliendo": {"animation": &"Salida", "fade": 0.1, "phase": &"capsize_phase", "once": true},
	&"nadando": {"animation": &"Nado", "fade": 0.15, "phase": &""},
}
# El canteo no es una instancia: es una pose que se suma a la que esté sonando, para
# cantear remando, girando o apoyando. De ella sólo cuentan los huesos de `EDGE_BONES`;
# `Root` lleva todo el cuerpo y la pala, y la cabeza se acomoda aparte.
const EDGES := [&"CanteoIzquierdo", &"CanteoDerecho"]
const EDGE_BONES: Array[StringName] = [&"Root", &"Head"]
