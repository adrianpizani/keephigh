extends RefCounted

# Lo que se le pide a un kayak. El casco (`river_hull.gd`) sólo lee esto: no sabe si lo
# escribió el teclado, una IA u otra persona. Cada movimiento nuevo suma acá su orden.
var paddle := false
var left := 0.0 # Cuánto girar a cada lado, de 0 a 1.
var right := 0.0
var edge := 0.0 # Cantear: -1, todo a la izquierda; 1, todo a la derecha.
var brace := false # Apoyo bajo, del lado que cantea.
var high_brace := false # Apoyo alto. Si se piden los dos, gana éste.
var roll := false # Boca abajo: intentar el roll. Sólo en el cuadro en que se pide.
var bail := false # Boca abajo: soltar el bote y salir.
var swim := Vector2.ZERO # Nadando: hacia dónde, en el suelo del río, de largo 1 como mucho.


# Nada de lo que se pida cuenta: está volcado o nadando.
func clear() -> void:
	paddle = false
	left = 0.0
	right = 0.0
	edge = 0.0
	brace = false
	high_brace = false
	roll = false
	bail = false


# Hacia dónde queda el giro: negativo, a la izquierda. Las dos juntas se anulan.
func turn() -> float:
	return right - left


# Si está gobernando el rumbo, aunque las dos se anulen.
func steering() -> bool:
	return left > 0.0 or right > 0.0
