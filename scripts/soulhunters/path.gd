class_name SHPath
extends RefCounted

## A predefined, densely sampled path. Actors store a distance along the path
## instead of a free world position, so they can never leave the trail.

var id: String = ""
var display_name: String = ""
var points: Array = []
var samples: PackedVector2Array = PackedVector2Array()
var cumulative: PackedFloat32Array = PackedFloat32Array()
var length: float = 0.0


func _init(p_id: String, p_name: String, p_points: Array, steps_per_segment: int = 14) -> void:
	id = p_id
	display_name = p_name
	for point: Variant in p_points:
		points.append(point)
	_resample(steps_per_segment)


func _resample(steps: int) -> void:
	samples = PackedVector2Array()
	cumulative = PackedFloat32Array()
	if points.size() < 2:
		return
	for i: int in range(points.size() - 1):
		var a: Vector2 = points[i]
		var b: Vector2 = points[i + 1]
		for step: int in range(steps):
			var t := float(step) / float(steps)
			samples.append(a.lerp(b, t))
	samples.append(points[points.size() - 1])
	var total := 0.0
	cumulative.append(0.0)
	for i: int in range(1, samples.size()):
		total += samples[i].distance_to(samples[i - 1])
		cumulative.append(total)
	length = total


func sample(distance: float) -> Vector2:
	if samples.is_empty():
		return Vector2.ZERO
	var target := clampf(distance, 0.0, length)
	var lo := 0
	var hi := cumulative.size() - 1
	while lo < hi - 1:
		var mid := (lo + hi) / 2
		if cumulative[mid] <= target:
			lo = mid
		else:
			hi = mid
	var span := cumulative[hi] - cumulative[lo]
	var t := 0.0 if span <= 0.001 else (target - cumulative[lo]) / span
	return samples[lo].lerp(samples[hi], t)


func tangent(distance: float) -> Vector2:
	var before := sample(maxf(0.0, distance - 3.0))
	var after := sample(minf(length, distance + 3.0))
	var direction := after - before
	if direction.length_squared() < 0.0001:
		return Vector2.RIGHT
	return direction.normalized()


func project(point: Vector2) -> Dictionary:
	var best_distance := 0.0
	var best_error := INF
	for i: int in range(samples.size() - 1):
		var a: Vector2 = samples[i]
		var b: Vector2 = samples[i + 1]
		var ab: Vector2 = b - a
		var squared := ab.length_squared()
		if squared <= 0.0001:
			continue
		var t := clampf((point - a).dot(ab) / squared, 0.0, 1.0)
		var closest := a + ab * t
		var error := point.distance_squared_to(closest)
		if error < best_error:
			best_error = error
			best_distance = cumulative[i] + sqrt(squared) * t
	return {"distance": best_distance, "error": sqrt(best_error)}


func draw_on(canvas: Node2D, active: bool = false) -> void:
	if samples.size() < 2:
		return
	var outer := Color("4b382d", 0.42 if active else 0.24)
	var inner := Color("d8c79f", 0.82 if active else 0.50)
	var center := Color("7fbf9a", 0.55 if active else 0.22)
	canvas.draw_polyline(samples, outer, 34.0)
	canvas.draw_polyline(samples, inner, 26.0)
	canvas.draw_polyline(samples, center, 3.0)
	for i: int in range(0, samples.size(), 14):
		var p: Vector2 = samples[i]
		canvas.draw_circle(p, 3.0, Color("4b382d", 0.45 if active else 0.25))
