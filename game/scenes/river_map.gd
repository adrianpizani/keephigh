@tool
extends RefCounted

# El río de prueba. Acá va sólo lo que pide el mapa; cómo se porta el agua sale de las
# reglas. Otro río es otro archivo como éste.

# El cauce, río abajo: [largo, grados que dobla, cuánto se corre de costado]. Negativo es
# hacia la izquierda. 25 unidades son un metro. Con el mismo largo, más grados es una
# curva más cerrada. El río se repite: al final tiene que quedar con el rumbo del principio.
const COURSE := [
	[100.0, 0.0],
	[230.0, 0.0, 100.0], # Una S.
	[370.0, 0.0, -190.0],
	[290.0, 0.0, 90.0],
	[730.0, 0.0],
	[726.0, -80.0], # Dos curvas cerradas: adentro el agua remonta.
	[900.0, 0.0],
	[726.0, 80.0],
	[280.0, 0.0],
	[726.0, 50.0], # Dos abiertas: adentro el agua sólo afloja.
	[900.0, 0.0],
	[726.0, -50.0],
]
# Mirando río abajo (+x), la margen izquierda es -y y la derecha +y.
# Estos mismos perfiles definen el dibujo y hasta dónde puede entrar el kayak.
const FAR_EDGE := [
	Vector2(0, -166), Vector2(260, -151), Vector2(590, -160), Vector2(930, -153),
	Vector2(1030, -155), Vector2(1100, -201), Vector2(1160, -222), Vector2(1220, -209),
	Vector2(1300, -167), Vector2(1360, -156), Vector2(1500, -152), Vector2(1620, -160)
]
const NEAR_EDGE := [
	Vector2(0, 157), Vector2(245, 163), Vector2(315, 154),
	Vector2(780, 158), Vector2(1040, 165), Vector2(1310, 153), Vector2(1560, 161)
]
# Escalones: dónde está cada uno, cuánto baja, cuánto se proyectan sus puntas
# sobre las costas y, en una recta, qué brazo es más largo (-1 izquierdo, 1
# derecho). En una curva manda la curva. El kayak mide 68 unidades y unos 2,7 m:
# 2,5 son 10 cm. Separación despareja: que no se lean como una escalera.
const LEDGES := [
	[3680.0, 2.5, 85.0, 0.0],
	[3985.0, 1.8, 25.0, 0.0],
	[4160.0, 2.2, 45.0, 0.6],
	[4238.0, 1.8, 30.0, -0.3],
	[4680.0, 2.5, 95.0, 0.0],
	[4965.0, 1.8, 30.0, 0.0],
	[5310.0, 2.5, 70.0, -0.5],
	[5412.0, 2.0, 40.0, 0.4],
	[5800.0, 2.2, 60.0, 0.1],
	[6170.0, 2.5, 80.0, 0.0],
	[6455.0, 2.0, 40.0, 0.0],
]
# Tandas de olas en agua abierta: dónde y a qué altura del ancho empiezan, qué alto tienen (25 son un metro) y
# cuántas son. Las que deja una roca de costa salen solas.
const WAVES := [
	[Vector2(4335, 10), 20.0, 4],
]
# Rocas de costa: distancia, margen (-1 izquierda, 1 derecha) y contorno, con x río
# abajo e `y` desde la orilla hacia el agua; lo negativo queda en tierra. Angostan el
# cauce y el agua se acelera en el paso. Dos enfrentadas harían un cañadón.
const HEADLANDS := [
	[690.0, -1, [Vector2(-150, -90), Vector2(-120, 20), Vector2(-70, 95), Vector2(-25, 145), Vector2(30, 160),
		Vector2(75, 130), Vector2(100, 60), Vector2(120, -30), Vector2(100, -100), Vector2(-30, -130)]],
]
# Tramos de costa rocosa: desde dónde y hasta dónde. En las dos márgenes, rocas grandes
# clavadas mitad en tierra y mitad en el agua, casi pegadas y con algún claro; detrás,
# en tierra, otras que son sólo dibujo.
const ROCKY_COAST := [[2470.0, 3330.0]]
# Rocas sobre los escalones: en cuál, a qué altura del ancho (-1 margen izquierda,
# 1 derecha), tamaño, si queda al ras, forma y si es redondeada. Quedan justo sobre
# el borde; lo que pasa ahí sale de `river_slope.gd` y `river_rock.gd`. Las que
# sobresalen no tapan la franja profunda, y contra la costa o están calzadas o
# dejan pasar al kayak: un hueco intermedio sería una trampa.
const LEDGE_ROCKS := [
	[0, -0.2, 40.0, false, "cuña", false],
	[0, 0.32, 26.0, true, "ancha", false],
	[0, 0.92, 36.0, false, "redonda", true],
	[1, -0.7, 28.0, true, "larga", true],
	[1, 0.88, 38.0, false, "diagonal", false],
	[2, 0.3, 30.0, false, "cuña", false],
	[2, -0.92, 38.0, false, "redonda", true],
	[3, -0.1, 28.0, true, "ancha", false],
	[3, 0.95, 36.0, false, "ancha", false],
	[4, -0.2, 44.0, false, "diagonal", false],
	[5, -0.68, 26.0, true, "ancha", true],
	[5, 0.1, 36.0, false, "cuña", false],
	[6, 0.88, 42.0, false, "redonda", false],
	[6, -0.75, 32.0, false, "diagonal", false],
	[7, -0.05, 32.0, true, "ancha", false],
	# Muchas en la misma línea: entre una y otra, una bajada.
	[8, -1.0, 28.0, false, "redonda", true],
	[8, -0.63, 33.0, false, "cuña", false],
	[8, 0.388, 23.0, false, "ancha", false],
	[8, 1.0, 30.0, false, "diagonal", false],
	[9, -0.36, 42.0, false, "cuña", false],
	[9, 0.25, 28.0, true, "redonda", true],
	[10, -0.92, 40.0, false, "diagonal", false],
	[10, 0.66, 26.0, true, "ancha", false],
]
# Montones: una roca grande de la costa con otras que le salen. Distancia, margen (-1
# izquierda, 1 derecha), tamaño de la grande, cuál (`PILES`, en `river_rock.gd`) y si va
# espejado. Un solo obstáculo macizo: en el medio del río parecería un colador.
const PILES := [
	[1345.0, 1, 46.0, "hombro", false],
	[1640.0, -1, 50.0, "escolta", false],
	[4450.0, -1, 54.0, "trepada", false],
]


# Rocas del todo sumergidas, lejos de un escalón: distancia, a qué altura del
# ancho, tamaño, cuánta agua tienen encima, forma y si es redondeada.
const SUNKEN_ROCKS := [
	[5195.0, -0.35, 42.0, 10.0, "ancha", true],
	[5590.0, 0.0, 42.0, 4.0, "ancha", false],
]
