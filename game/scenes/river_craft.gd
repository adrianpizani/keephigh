extends RefCounted

# Dibujo del conjunto en la misma cámara isométrica del río.
# El casco es un volumen sobre el agua: cubierta, costado y bañera.
# El largo sigue las puntas del casco. El kayakista se mide contra la bañera.
# El rumbo gira el objeto en el agua, de forma continua.

const DECK := 5.6
const SIDE := 0.5
const BOW := 36.0
const STERN := 32.0
const SEAT := Vector2(-2.0, 0.0)


func draw(view, hull) -> void:
	var ring := hull_ring()
	draw_shadow(view, hull, ring)
	draw_sides(view, hull, ring)
	draw_deck(view, hull, ring)
	draw_cockpit(view, hull)
	draw_paddler(view, hull)
	draw_cockpit_lip(view, hull)
	view.draw_set_transform(Vector2.ZERO)


func hull_ring() -> PackedVector2Array:
	var points := PackedVector2Array()
	var count := 48
	for i in count:
		var angle := TAU * float(i) / float(count)
		var along_axis := cos(angle)
		var across_axis := sin(angle)
		var along: float
		if along_axis >= 0.0:
			along = along_axis * BOW
		else:
			along = -STERN * pow(absf(along_axis), 0.62)
		var taper: float = pow(maxf(0.0, 1.0 - along_axis * along_axis), 0.42)
		if along_axis > 0.45:
			taper *= lerpf(1.0, 0.18, smoothstep(0.45, 1.0, along_axis))
		if along_axis < -0.35:
			taper = maxf(taper, lerpf(0.62, taper, smoothstep(-1.0, -0.35, along_axis)))
		if along_axis < -0.78:
			taper = maxf(taper, 0.5)
		points.append(Vector2(along, across_axis * 9.2 * taper))
	return points


func draw_shadow(view, hull, ring: PackedVector2Array) -> void:
	var points := PackedVector2Array()
	for local in ring:
		points.append(at(view, hull, local * 1.04, 0.0))
	view.draw_colored_polygon(points, Color(0.05, 0.12, 0.14, 0.28))


func draw_sides(view, hull, ring: PackedVector2Array) -> void:
	for i in ring.size():
		var a: Vector2 = ring[i]
		var b: Vector2 = ring[(i + 1) % ring.size()]
		var mid: Vector2 = (a + b) * 0.5
		var side := Color("#b85a12") if mid.y >= 0.0 else Color("#d56a16")
		if mid.x < -18.0:
			side = side.darkened(0.08)
		view.draw_colored_polygon(PackedVector2Array([
			at(view, hull, a, SIDE),
			at(view, hull, b, SIDE),
			at(view, hull, b, DECK),
			at(view, hull, a, DECK),
		]), side)
		view.draw_line(at(view, hull, a, SIDE + 0.7), at(view, hull, b, SIDE + 0.7), Color(0.35, 0.16, 0.05, 0.35), 1.0, true)


func draw_deck(view, hull, ring: PackedVector2Array) -> void:
	var points := PackedVector2Array()
	var crown := PackedVector2Array()
	for local in ring:
		points.append(at(view, hull, local, DECK))
		crown.append(at(view, hull, local * 0.72, DECK + 0.55))
	view.draw_colored_polygon(points, Color("#e07b1c"))
	view.draw_colored_polygon(crown, Color("#f08a22"))
	var ridge_a: Vector2 = at(view, hull, Vector2(-20, 0), DECK + 0.7)
	var ridge_b: Vector2 = at(view, hull, Vector2(24, 0), DECK + 0.7)
	view.draw_line(ridge_a, ridge_b, Color(1.0, 0.82, 0.48, 0.5), 1.3, true)
	draw_handle(view, hull, Vector2(24, 0))
	draw_handle(view, hull, Vector2(-22, 0))
	draw_handle(view, hull, Vector2(9, 6.2))
	draw_handle(view, hull, Vector2(9, -6.2))
	draw_handle(view, hull, Vector2(-12, 6.0))
	draw_handle(view, hull, Vector2(-12, -6.0))


func draw_handle(view, hull, local: Vector2) -> void:
	var a: Vector2 = at(view, hull, local + Vector2(-1.7, 0), DECK + 0.85)
	var b: Vector2 = at(view, hull, local + Vector2(1.7, 0), DECK + 0.85)
	view.draw_line(a, b, Color("#2a2d31"), 1.5, true)
	view.draw_circle(a, 0.7, Color("#1c1f22"))
	view.draw_circle(b, 0.7, Color("#1c1f22"))


func draw_cockpit(view, hull) -> void:
	fill_ellipse(view, hull, Vector2(-1.2, 0), 12.6, 6.8, DECK + 0.15, Color("#c46816"))
	draw_coaming(view, hull)
	fill_ellipse(view, hull, Vector2(-1.2, 0), 10.4, 5.3, DECK + 0.2, Color("#14161a"))
	fill_ellipse(view, hull, Vector2(-2.6, 0), 4.0, 3.2, DECK + 0.28, Color("#23262c"))


func draw_coaming(view, hull) -> void:
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	for i in 20:
		var angle := TAU * float(i) / 20.0
		var rim := Vector2(-1.2 + cos(angle) * 11.6, sin(angle) * 6.1)
		outer.append(at(view, hull, rim, DECK + 1.15))
		inner.append(at(view, hull, Vector2(-1.2 + cos(angle) * 10.5, sin(angle) * 5.4), DECK + 1.05))
	for i in 20:
		var next := (i + 1) % 20
		view.draw_colored_polygon(PackedVector2Array([outer[i], outer[next], inner[next], inner[i]]), Color("#d4781c"))
	view.draw_polyline(outer, Color("#f0a24a"), 1.2, true)


func draw_cockpit_lip(view, hull) -> void:
	var points := PackedVector2Array()
	for i in 13:
		var angle := PI * float(i) / 12.0
		var local := Vector2(-1.2 + cos(angle) * 11.4, sin(angle) * 6.05)
		points.append(at(view, hull, local, DECK + 1.2))
	view.draw_polyline(points, Color("#efb05a"), 1.5, true)


func draw_paddler(view, hull) -> void:
	var yaw: float = hull.heading + hull.torso_yaw
	var grip := paddle_pose(hull)
	draw_skirt(view, hull)
	draw_body(view, hull, yaw)
	draw_head_piece(view, hull, yaw)
	draw_arms(view, hull, yaw, grip, true)
	draw_paddle(view, hull, grip)
	draw_arms(view, hull, yaw, grip, false)
	draw_hand(view, hull, grip.left_hand, grip.hand_h, grip.shaft)
	draw_hand(view, hull, grip.right_hand, grip.hand_h, grip.shaft)


func paddle_pose(hull) -> Dictionary:
	var blend: float = hull.stroke_blend
	var swing: float = sin(hull.stroke_phase)
	var center: Vector2 = SEAT + Vector2(4.2 + swing * 2.6 * blend, swing * 1.15 * blend)
	var shaft := Vector2(cos(hull.paddle_angle), sin(hull.paddle_angle))
	var left_h: float = DECK + 7.4 + swing * 2.8 * blend
	var right_h: float = DECK + 7.4 - swing * 2.8 * blend
	return {
		"center": center,
		"shaft": shaft,
		"left_hand": center - shaft * 5.6,
		"right_hand": center + shaft * 5.6,
		"left_tip": center - shaft * 21.5,
		"right_tip": center + shaft * 21.5,
		"left_h": left_h,
		"right_h": right_h,
		"hand_h": DECK + 7.5,
	}


func draw_skirt(view, hull) -> void:
	fill_ellipse(view, hull, SEAT + Vector2(0.4, 0), 6.2, 4.8, DECK + 0.45, Color("#121417"))


func draw_body(view, hull, yaw: float) -> void:
	var forward := Vector2(cos(yaw - hull.heading), sin(yaw - hull.heading))
	var side := Vector2(-forward.y, forward.x)
	var lean: float = hull.torso_lean
	var chest: Vector2 = SEAT + forward * (0.35 + lean * 2.4)
	draw_round(view, hull, chest - forward * 0.15, 3.2, 3.7, DECK + 1.4, DECK + 5.0, Color("#d4a02c"))
	draw_round(view, hull, chest, 3.4, 4.4, DECK + 4.2, DECK + 10.4, Color("#e2b433"))
	draw_round(view, hull, chest + side * 3.7, 1.8, 1.7, DECK + 8.6, DECK + 10.6, Color("#e2b433"))
	draw_round(view, hull, chest - side * 3.7, 1.8, 1.7, DECK + 8.6, DECK + 10.6, Color("#e2b433"))
	draw_vest(view, hull, chest, forward, side)
	fill_ellipse(view, hull, chest + forward * 0.7, 1.4, 1.5, DECK + 10.7, Color("#1b1e22"))


func draw_vest(view, hull, chest: Vector2, forward: Vector2, side: Vector2) -> void:
	draw_round(view, hull, chest + forward * 1.35, 1.9, 3.7, DECK + 5.0, DECK + 9.8, Color("#2aa7a2"))
	view.draw_line(
		at(view, hull, chest + forward * 1.5 + side * 3.2, DECK + 7.2),
		at(view, hull, chest + forward * 1.5 - side * 3.2, DECK + 7.2),
		Color("#1c2428"),
		1.8,
		true
	)
	view.draw_line(
		at(view, hull, chest + side * 2.0, DECK + 10.3),
		at(view, hull, chest + forward * 1.6 + side * 2.3, DECK + 8.6),
		Color("#1d6f6c"),
		1.5,
		true
	)
	view.draw_line(
		at(view, hull, chest - side * 2.0, DECK + 10.3),
		at(view, hull, chest + forward * 1.6 - side * 2.3, DECK + 8.6),
		Color("#1d6f6c"),
		1.5,
		true
	)


func draw_head_piece(view, hull, yaw: float) -> void:
	var forward := Vector2(cos(yaw - hull.heading), sin(yaw - hull.heading))
	var side := Vector2(-forward.y, forward.x)
	var head: Vector2 = SEAT + forward * (1.15 + hull.torso_lean * 2.4)
	fill_ellipse(view, hull, head + forward * 1.55, 1.85, 1.45, DECK + 11.7, Color("#e2b089"))
	fill_ellipse(view, hull, head + forward * 1.95 + side * 0.5, 0.26, 0.2, DECK + 11.9, Color("#3a2a22"))
	fill_ellipse(view, hull, head + forward * 1.95 - side * 0.5, 0.26, 0.2, DECK + 11.9, Color("#3a2a22"))
	draw_round(view, hull, head, 3.05, 2.9, DECK + 11.5, DECK + 15.0, Color("#2f7ec8"))
	fill_ellipse(view, hull, head, 3.2, 3.05, DECK + 13.2, Color("#3484c8"))
	fill_ellipse(view, hull, head - forward * 0.15, 2.4, 2.25, DECK + 14.9, Color("#3d8fd4"))
	var brim_a: Vector2 = at(view, hull, head + forward * 2.8 + side * 1.9, DECK + 11.65)
	var brim_b: Vector2 = at(view, hull, head + forward * 2.8 - side * 1.9, DECK + 11.65)
	view.draw_line(brim_a, brim_b, Color("#2568a8"), 1.8, true)


func draw_paddle(view, hull, grip: Dictionary) -> void:
	var left: Vector2 = grip.left_tip
	var right: Vector2 = grip.right_tip
	var shaft: Vector2 = grip.shaft
	view.draw_line(at(view, hull, left, grip.left_h), at(view, hull, right, grip.right_h), Color("#1b1d21"), 2.4, true)
	view.draw_line(at(view, hull, left, grip.left_h + 0.35), at(view, hull, right, grip.right_h + 0.35), Color("#3a3e44"), 1.0, true)
	draw_blade(view, hull, left, shaft, grip.left_h)
	draw_blade(view, hull, right, shaft, grip.right_h)


func draw_blade(view, hull, tip: Vector2, shaft: Vector2, height: float) -> void:
	var along := shaft.normalized()
	var across := Vector2(-along.y, along.x)
	var face := PackedVector2Array()
	for i in 14:
		var angle := TAU * float(i) / 14.0
		var width: float = 2.7 if cos(angle) < 0.2 else 2.15
		var local: Vector2 = tip + along * cos(angle) * 6.4 + across * sin(angle) * (width + 0.35)
		face.append(at(view, hull, local, height + 0.2))
	fill_poly(view, face, Color("#1c1f24"))
	view.draw_line(at(view, hull, tip - along * 3.6, height + 0.35), at(view, hull, tip + along * 3.4, height + 0.35), Color("#3c424a"), 1.1, true)


func draw_arms(view, hull, yaw: float, grip: Dictionary, far_only: bool) -> void:
	var forward := Vector2(cos(yaw - hull.heading), sin(yaw - hull.heading))
	var side := Vector2(-forward.y, forward.x)
	var left_shoulder: Vector2 = SEAT + forward * (0.55 + hull.torso_lean * 2.0) + side * 3.7
	var right_shoulder: Vector2 = SEAT + forward * (0.55 + hull.torso_lean * 2.0) - side * 3.7
	var left_hand: Vector2 = grip.left_hand
	var right_hand: Vector2 = grip.right_hand
	if left_shoulder.distance_squared_to(right_hand) + right_shoulder.distance_squared_to(left_hand) < left_shoulder.distance_squared_to(left_hand) + right_shoulder.distance_squared_to(right_hand):
		left_hand = grip.right_hand
		right_hand = grip.left_hand
	var left_far: bool = at(view, hull, left_hand, grip.hand_h).y < at(view, hull, right_hand, grip.hand_h).y
	if far_only == left_far:
		draw_arm(view, hull, left_shoulder, left_hand, side, 1.0, grip.hand_h)
	else:
		draw_arm(view, hull, right_shoulder, right_hand, side, -1.0, grip.hand_h)


func draw_arm(view, hull, shoulder: Vector2, hand: Vector2, side: Vector2, side_sign: float, hand_h: float) -> void:
	var elbow: Vector2 = shoulder.lerp(hand, 0.5) + side * side_sign * 1.8 + Vector2(0.6, 0)
	var shoulder_h: float = DECK + 10.0
	var elbow_h: float = DECK + 7.8
	draw_limb(view, hull, shoulder, shoulder_h, elbow, elbow_h, Color("#d4a02c"), 3.4)
	draw_limb(view, hull, elbow, elbow_h, hand, hand_h, Color("#e2b433"), 2.9)
	fill_ellipse(view, hull, shoulder, 1.55, 1.4, shoulder_h, Color("#e2b433"))
	fill_ellipse(view, hull, elbow, 1.25, 1.15, elbow_h, Color("#d4a02c"))
	fill_ellipse(view, hull, hand.lerp(elbow, 0.18), 1.05, 0.95, hand_h, Color("#1b1e22"))


func draw_hand(view, hull, hand: Vector2, height: float, shaft: Vector2) -> void:
	fill_ellipse(view, hull, hand, 1.25, 1.1, height + 0.15, Color("#e2b089"))
	var across := Vector2(-shaft.y, shaft.x).normalized()
	view.draw_line(
		at(view, hull, hand - across * 0.7, height + 0.35),
		at(view, hull, hand + across * 0.7, height + 0.35),
		Color("#c99572"),
		1.2,
		true
	)


func draw_limb(view, hull, a: Vector2, ah: float, b: Vector2, bh: float, color: Color, width: float) -> void:
	view.draw_line(at(view, hull, a, ah), at(view, hull, b, bh), color, width, true)


func draw_volume(view, hull, center: Vector2, forward: Vector2, side: Vector2, half_forward: float, half_side: float, low: float, high: float, color: Color) -> void:
	var corners: Array[Vector2] = [
		center + forward * half_forward + side * half_side * 0.72,
		center + forward * half_forward - side * half_side * 0.72,
		center - forward * half_forward - side * half_side,
		center - forward * half_forward + side * half_side,
	]
	for i in corners.size():
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[(i + 1) % corners.size()]
		var mid: Vector2 = (a + b) * 0.5
		var shade: Color = color.darkened(0.18) if mid.y >= center.y else color.darkened(0.05)
		fill_poly(view, PackedVector2Array([
			at(view, hull, a, low),
			at(view, hull, b, low),
			at(view, hull, b, high),
			at(view, hull, a, high),
		]), shade)
	var top := PackedVector2Array()
	for corner in corners:
		top.append(at(view, hull, corner, high))
	fill_poly(view, top, color.lightened(0.08))
	fill_ellipse(view, hull, center, half_forward * 0.92, half_side * 0.9, high + 0.05, color.lightened(0.12))


func fill_poly(view, points: PackedVector2Array, color: Color) -> void:
	if points.size() < 3:
		return
	var area := 0.0
	for i in points.size():
		var a: Vector2 = points[i]
		var b: Vector2 = points[(i + 1) % points.size()]
		area += a.x * b.y - b.x * a.y
	if absf(area) < 0.8:
		return
	view.draw_colored_polygon(points, color)


func draw_round(view, hull, center: Vector2, along: float, across: float, low: float, high: float, color: Color) -> void:
	var steps := 5
	for i in steps:
		var t := float(i) / float(steps - 1)
		var height: float = lerpf(low, high, t)
		var bulge: float = 0.86 + 0.14 * sin(t * PI)
		var shade: Color = color.darkened(0.12 * (1.0 - t))
		fill_ellipse(view, hull, center, along * bulge, across * bulge, height, shade)
	fill_ellipse(view, hull, center, along * 0.92, across * 0.9, high, color.lightened(0.1))


func fill_ellipse(view, hull, center: Vector2, along: float, across: float, height: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 18:
		var angle := TAU * float(i) / 18.0
		points.append(at(view, hull, center + Vector2(cos(angle) * along, sin(angle) * across), height))
	fill_poly(view, points, color)


func world_of(view, hull, local: Vector2) -> Vector2:
	var c := cos(hull.heading)
	var s := sin(hull.heading)
	return hull.position(view) + Vector2(local.x * c - local.y * s, local.x * s + local.y * c)


func at(view, hull, local: Vector2, height: float) -> Vector2:
	return view.iso(world_of(view, hull, local), height)
