class_name Rope
extends Node2D
## Egy zsinór. A logikai alakja egy Curve2D (fej -> kivezető pont),
## a látványa egy Verlet-lánc, ami rugóval követi a célpozíciókat.
## A "slide" érték azt mondja meg, mennyit csúszott a zsinór a saját
## útján a kivezető felé.

signal removed(rope: Rope)

const SEG := 12.0           # láncszemek távolsága (px)
const WIDTH := 18.0         # zsinór vastagsága
const GAP := 12.0           # rés a kereszteződésekben (a körvonal többlete)
const STIFFNESS := 0.35     # mennyire húzza a rugó a célpontok felé
const DAMPING := 0.86       # Verlet csillapítás
const BACK_SPEED := 900.0   # visszaugrás sebessége (px/s)
const OUT_SPEED := 1400.0   # kihúzás sebessége (px/s)

enum State { IDLE, DRAG, BACK, OUT }

var color := Color("#D85A30")
var layer := 0
var curve := Curve2D.new()
var length := 0.0
var exit_point := Vector2.ZERO
var exit_dir := Vector2.DOWN
var slide := 0.0

var _state := State.IDLE
var _pts := PackedVector2Array()
var _prev := PackedVector2Array()
var _flash := 0.0
var _bg := Color.WHITE
var _outline := Line2D.new()
var _body := Line2D.new()


func setup(data: Dictionary, bg: Color) -> void:
	color = Color(str(data.get("color", "#D85A30")))
	layer = int(data.get("layer", 0))
	_bg = bg

	var cps := PackedVector2Array()
	for p in data.get("points", []):
		cps.append(Vector2(float(p[0]), float(p[1])))
	if cps.size() < 2:
		push_error("A zsinórhoz legalább 2 pont kell")
		return

	_build_curve(cps)
	length = curve.get_baked_length()
	var baked := curve.get_baked_points()
	exit_point = baked[baked.size() - 1]
	exit_dir = (baked[baked.size() - 1] - baked[baked.size() - 2]).normalized()

	var count := maxi(2, int(length / SEG) + 1)
	_pts.resize(count)
	_prev.resize(count)
	for i in count:
		_pts[i] = _target(i * SEG)
		_prev[i] = _pts[i]

	# Két vonal: alul egy háttérszínű, vastagabb "körvonal", ami kivágja
	# a rést az alatta futó szálakon, felette maga a zsinór.
	for line in [_outline, _body]:
		line.joint_mode = Line2D.LINE_JOINT_ROUND
		line.begin_cap_mode = Line2D.LINE_CAP_ROUND
		line.end_cap_mode = Line2D.LINE_CAP_ROUND
		line.antialiased = true
		line.show_behind_parent = true
		add_child(line)
	_outline.width = WIDTH + GAP
	_outline.default_color = bg
	_body.width = WIDTH
	_body.default_color = color
	_sync_lines()


func _build_curve(cps: PackedVector2Array) -> void:
	# Catmull-Rom simítás Bézier-érintőkkel.
	curve.bake_interval = 6.0
	var n := cps.size()
	for i in n:
		var prev_p := cps[maxi(i - 1, 0)]
		var next_p := cps[mini(i + 1, n - 1)]
		var t := (next_p - prev_p) / 6.0
		curve.add_point(cps[i], -t, t)


func path_points() -> PackedVector2Array:
	return curve.get_baked_points()


func head_position() -> Vector2:
	return _pts[0] if not _pts.is_empty() else Vector2.ZERO


func begin_drag() -> void:
	_state = State.DRAG


func spring_back() -> void:
	_state = State.BACK


func pull_out() -> void:
	_state = State.OUT


func flash() -> void:
	_flash = 1.0


func _target(d: float) -> Vector2:
	var x := d + slide
	if x <= length:
		return curve.sample_baked(x)
	return exit_point + exit_dir * (x - length)


func _physics_process(delta: float) -> void:
	if _pts.is_empty():
		return

	match _state:
		State.BACK:
			slide = move_toward(slide, 0.0, BACK_SPEED * delta)
			if is_zero_approx(slide):
				_state = State.IDLE
		State.OUT:
			slide += OUT_SPEED * delta
			if slide > length * 2.0 + 60.0:
				removed.emit(self)
				queue_free()
				return

	# Verlet + rugó a célpozíciók felé -> puha, rugózó mozgás.
	var n := _pts.size()
	for i in n:
		var p := _pts[i]
		var v := (p - _prev[i]) * DAMPING
		_prev[i] = p
		_pts[i] = (p + v).lerp(_target(i * SEG), STIFFNESS)

	# Távolságkényszer: a lánc nem nyúlik meg.
	for i in n - 1:
		var delta_v := _pts[i + 1] - _pts[i]
		var dist := delta_v.length()
		if dist < 0.001:
			continue
		var off := delta_v * ((dist - SEG) / dist * 0.5)
		_pts[i] += off
		_pts[i + 1] -= off

	if _state == State.DRAG:
		_pts[0] = _target(0.0)

	_flash = move_toward(_flash, 0.0, delta * 2.5)
	_sync_lines()
	queue_redraw()


func _sync_lines() -> void:
	_outline.points = _pts
	_body.points = _pts
	_body.default_color = color.lerp(Color.WHITE, _flash * 0.45)


func _draw() -> void:
	if _pts.is_empty():
		return
	# A fej (a megfogható vég) egy kis "dugó".
	var c := color.darkened(0.12).lerp(Color.WHITE, _flash * 0.45)
	draw_circle(_pts[0], WIDTH * 0.95 + GAP * 0.5, _bg)
	draw_circle(_pts[0], WIDTH * 0.95, c)
	draw_circle(_pts[0], WIDTH * 0.35, _bg)
