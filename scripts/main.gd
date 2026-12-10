extends Node2D
## Pálya betöltése, a felül/alul logika és a bemenet kezelése.
## A szabály: egy kábel akkor húzható ki, ha egyetlen még pályán lévő,
## magasabb rétegű kábel sem keresztezi.
## Gyűrű: a gyűrűvel összefogott kábelek egy csoportot alkotnak; csak együtt
## mozognak, és csak akkor jönnek ki, ha a csoporton kívül semmi sincs rajtuk.

const SCREEN := Vector2(720, 1280)
const BOARD_POS := Vector2(60, 240)
const BOARD_SIZE := Vector2(600, 800)
const GRAB_RADIUS := 48.0     # mekkora körben lehet megfogni a fejet
const TENSION := 18.0         # ennyit enged egy lefogott zsinór
const PULL_OUT_RATIO := 0.3   # a hossz ekkora részénél elengedve kicsúszik

var levels: Array[String] = []
var level_index := 0
var ropes: Array[Rope] = []
var blockers := {}            # Rope -> Array[Rope] (ami rajta fekszik)
var group := {}               # Rope -> Array[Rope] (gyűrűvel összefogott csoport)
var rings: Array = []         # [Rope a, Rope b, ív a-n]
var grabbed: Rope = null
var leaving := 0
var busy := false
var load_token := 0

var board: Control
var sockets: Node2D
var title: Label
var sector: Label
var done_label: Label
var hint: Label


func _ready() -> void:
	RenderingServer.set_default_clear_color(Look.BG)
	_build_ui()
	levels = _find_levels()
	_load_level(0)


func _find_levels() -> Array[String]:
	var out: Array[String] = []
	for f in DirAccess.get_files_at("res://levels"):
		if f.ends_with(".json"):
			out.append("res://levels/" + f)
	out.sort()
	return out


func _build_ui() -> void:
	board = Control.new()
	board.position = BOARD_POS
	board.size = BOARD_SIZE
	board.clip_contents = true
	board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board.draw.connect(_draw_board)
	add_child(board)

	# A kivezető foglalatok a szálak fölött vannak (betöltéskor a lista végére kerül).
	sockets = Node2D.new()
	board.add_child(sockets)
	sockets.draw.connect(_draw_sockets)

	title = Label.new()
	title.position = Vector2(64, 104)
	title.add_theme_font_size_override("font_size", 52)
	title.add_theme_color_override("font_color", Look.TEXT)
	title.add_theme_color_override("font_outline_color", Color(Look.CYAN, 0.3))
	title.add_theme_constant_override("outline_size", 10)
	add_child(title)

	sector = Label.new()
	sector.position = Vector2(300, 122)
	sector.add_theme_font_size_override("font_size", 20)
	sector.add_theme_color_override("font_color", Color(Look.CYAN, 0.75))
	add_child(sector)

	var restart := Button.new()
	restart.text = "↻"
	restart.flat = true
	restart.position = Vector2(572, 84)
	restart.custom_minimum_size = Vector2(96, 96)
	restart.add_theme_font_size_override("font_size", 52)
	restart.add_theme_color_override("font_color", Look.CYAN)
	restart.add_theme_color_override("font_hover_color", Look.TEXT)
	restart.add_theme_color_override("font_pressed_color", Look.TEXT)
	restart.pressed.connect(func() -> void: _load_level(level_index))
	add_child(restart)

	done_label = Label.new()
	done_label.text = "Kész!"
	done_label.position = Vector2(0, 1090)
	done_label.size = Vector2(SCREEN.x, 80)
	done_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	done_label.add_theme_font_size_override("font_size", 48)
	done_label.add_theme_color_override("font_color", Look.CYAN)
	done_label.visible = false
	add_child(done_label)

	hint = Label.new()
	hint.position = Vector2(60, 1176)
	hint.size = Vector2(600, 80)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 24)
	hint.add_theme_color_override("font_color", Color(Look.CYAN, 0.8))
	add_child(hint)


func _draw() -> void:
	# Háttér, oldalsávok, díszítő vonalak és a fém keret a tábla körül.
	draw_rect(Rect2(Vector2(-400, -400), SCREEN + Vector2(800, 800)), Look.BG)
	draw_rect(Rect2(0, 0, 26, SCREEN.y), Look.SIDE)
	draw_rect(Rect2(SCREEN.x - 26, 0, 26, SCREEN.y), Look.SIDE)
	for y in [520.0, 700.0, 880.0]:
		draw_rect(Rect2(10, y, 4, 44), Color(Look.CYAN, 0.55))
		draw_rect(Rect2(SCREEN.x - 14, y, 4, 44), Color(Look.CYAN, 0.55))
	draw_rect(Rect2(64, 84, 110, 6), Color(Look.CYAN, 0.25))
	draw_polyline(PackedVector2Array([Vector2(390, 190), Vector2(470, 190), Vector2(540, 140), Vector2(572, 140)]),
		Color(Look.CYAN, 0.3), 2.0, true)
	draw_polyline(PackedVector2Array([Vector2(170, 1110), Vector2(220, 1160), Vector2(560, 1160)]),
		Color(Look.CYAN, 0.25), 2.0, true)

	var r := Rect2(BOARD_POS, BOARD_SIZE).grow(16)
	draw_colored_polygon(Look.chamfer(r.grow(4), 40), Color(Look.CYAN, 0.08))
	draw_colored_polygon(Look.chamfer(r, 36), Look.METAL_DARK)
	draw_colored_polygon(Look.chamfer(r.grow(-3), 34), Look.METAL)
	draw_polyline(_closed(Look.chamfer(r.grow(-5), 33)), Look.METAL_LIGHT, 1.5, true)
	draw_colored_polygon(Look.chamfer(r.grow(-11), 30), Look.METAL_DARK)
	var cx := r.get_center().x
	draw_rect(Rect2(cx - 90, r.position.y - 1, 180, 5), Look.CYAN)
	draw_rect(Rect2(cx - 90, r.end.y - 4, 180, 5), Look.CYAN)


func _draw_board() -> void:
	# A tábla belseje: sötét panel, rácsvonalak, sarokjelölők.
	board.draw_colored_polygon(Look.chamfer(Rect2(Vector2.ZERO, BOARD_SIZE), 26), Look.PANEL)
	for x in range(50, int(BOARD_SIZE.x), 50):
		board.draw_line(Vector2(x, 0), Vector2(x, BOARD_SIZE.y), Look.GRID_MAJOR if x % 150 == 0 else Look.GRID, 1.0)
	for y in range(50, int(BOARD_SIZE.y), 50):
		board.draw_line(Vector2(0, y), Vector2(BOARD_SIZE.x, y), Look.GRID_MAJOR if y % 150 == 0 else Look.GRID, 1.0)
	var c := Color(Look.CYAN, 0.35)
	var m := 28.0
	var l := 30.0
	var w := BOARD_SIZE
	for corner in [[Vector2(m, m), 1, 1], [Vector2(w.x - m, m), -1, 1], [Vector2(m, w.y - m), 1, -1], [Vector2(w.x - m, w.y - m), -1, -1]]:
		var p: Vector2 = corner[0]
		board.draw_polyline(PackedVector2Array([p + Vector2(0, l * corner[2]), p, p + Vector2(l * corner[1], 0)]), c, 2.0)


func _closed(p: PackedVector2Array) -> PackedVector2Array:
	var out := p.duplicate()
	out.append(p[0])
	return out


func _load_level(i: int) -> void:
	load_token += 1
	busy = false
	grabbed = null
	leaving = 0
	done_label.visible = false
	for r in board.get_children():
		if r is Rope:
			r.queue_free()
	ropes.clear()
	blockers.clear()
	group.clear()
	rings.clear()

	if levels.is_empty():
		title.text = "Nincs pálya"
		return
	level_index = wrapi(i, 0, levels.size())
	var data = JSON.parse_string(FileAccess.get_file_as_string(levels[level_index]))
	if typeof(data) != TYPE_DICTIONARY:
		push_error("Hibás pályafájl: " + levels[level_index])
		return

	title.text = "%d. pálya" % (level_index + 1)
	sector.text = "[ SECTOR // %02d ]" % (level_index + 1)
	hint.text = str(data.get("hint", ""))
	var defs: Array = data.get("ropes", [])
	var by_index := {}
	var order := range(defs.size())
	order.sort_custom(func(a, b): return int(defs[a].get("layer", 0)) < int(defs[b].get("layer", 0)))
	for k in order:
		var r := Rope.new()
		board.add_child(r)   # rétegsorrendben -> a felső kábel rajzolódik később
		r.setup(defs[k], Look.PANEL)
		r.removed.connect(_on_rope_removed)
		ropes.append(r)
		by_index[k] = r
		group[r] = [r]
	board.move_child(sockets, -1)
	_compute_blockers()
	for pair in data.get("rings", []):
		_add_ring(by_index.get(int(pair[0])), by_index.get(int(pair[1])))
	sockets.queue_redraw()


func _add_ring(a: Rope, b: Rope) -> void:
	if a == null or b == null or a == b:
		push_warning("Hibás gyűrű a pályafájlban")
		return
	var hit := _first_crossing(a.path_points(), b.path_points())
	if hit.is_empty():
		push_warning("A gyűrűs kábelek nem keresztezik egymást")
		return
	rings.append([a, b, hit[1]])
	# a két csoport egyesítése
	var merged: Array = group[a].duplicate()
	for r in group[b]:
		if not r in merged:
			merged.append(r)
	for r in merged:
		group[r] = merged


func _first_crossing(p: PackedVector2Array, q: PackedVector2Array) -> Array:
	## [pont, ív a p mentén] az első kereszteződésnél, vagy [] ha nincs.
	var arc := 0.0
	for i in p.size() - 1:
		for j in q.size() - 1:
			var x = Geometry2D.segment_intersects_segment(p[i], p[i + 1], q[j], q[j + 1])
			if x != null:
				return [x, arc + p[i].distance_to(x)]
		arc += p[i].distance_to(p[i + 1])
	return []


func _compute_blockers() -> void:
	for r in ropes:
		blockers[r] = []
	for i in ropes.size():
		for j in range(i + 1, ropes.size()):
			var a := ropes[i]
			var b := ropes[j]
			if not _polylines_cross(a.path_points(), b.path_points()):
				continue
			if a.layer < b.layer:
				blockers[a].append(b)
			elif b.layer < a.layer:
				blockers[b].append(a)
			else:
				push_warning("Két azonos rétegű zsinór keresztezi egymást")


func _polylines_cross(p: PackedVector2Array, q: PackedVector2Array) -> bool:
	for i in p.size() - 1:
		for j in q.size() - 1:
			if Geometry2D.segment_intersects_segment(p[i], p[i + 1], q[j], q[j + 1]) != null:
				return true
	return false


func _is_free(r: Rope) -> bool:
	## A kábel (és a csoportja) szabad, ha a csoporton kívül semmi sincs rajta.
	var members: Array = group.get(r, [r])
	for m in members:
		for b in blockers.get(m, []):
			if b in ropes and not b in members:
				return false
	return true


func _process(_delta: float) -> void:
	if not rings.is_empty():
		sockets.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if busy:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_try_grab(board.get_local_mouse_position())
		else:
			_release()
	elif event is InputEventMouseMotion and grabbed != null:
		_drag(board.get_local_mouse_position())


func _try_grab(p: Vector2) -> void:
	for k in range(ropes.size() - 1, -1, -1):
		var r := ropes[k]
		if r.head_position().distance_to(p) <= GRAB_RADIUS:
			grabbed = r
			for m in group[r]:
				m.begin_drag()
			return


func _drag(p: Vector2) -> void:
	var r := grabbed
	var want := r.curve.get_closest_offset(p)
	var members: Array = group[r]
	if _is_free(r):
		r.slide = want
	else:
		# Lefogva: csak egy kicsit enged, aztán megfeszül.
		r.slide = TENSION * tanh(want / (TENSION * 2.0))
		if want > TENSION * 1.5:
			for m in members:
				for b in blockers[m]:
					if b in ropes and not b in members:
						b.flash()
	# a csoport többi tagja arányosan együtt csúszik
	for m in members:
		if m != r:
			m.slide = r.slide / r.length * m.length


func _release() -> void:
	if grabbed == null:
		return
	var r := grabbed
	grabbed = null
	var members: Array = group[r]
	if _is_free(r) and r.slide > r.length * PULL_OUT_RATIO:
		for m in members:
			ropes.erase(m)
			leaving += 1
			m.pull_out()
		sockets.queue_redraw()
	else:
		for m in members:
			m.spring_back()


func _on_rope_removed(_r: Rope) -> void:
	leaving -= 1
	if ropes.is_empty() and leaving <= 0:
		_win()


func _win() -> void:
	busy = true
	done_label.visible = true
	var token := load_token
	await get_tree().create_timer(1.2).timeout
	if token == load_token:
		_load_level(level_index + 1)


func _draw_sockets() -> void:
	for r in ropes:
		Look.socket(sockets, r.exit_point, r.color, 26.0)
	for ring in rings:
		var a: Rope = ring[0]
		if not is_instance_valid(a):
			continue
		var d: float = ring[2]
		var pos := a.point_at(d)
		var dir := a.point_at(d + 6.0) - a.point_at(d - 6.0)
		Look.ring(sockets, pos, dir.angle() + PI / 2.0, 20.0)
