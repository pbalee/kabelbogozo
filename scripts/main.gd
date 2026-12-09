extends Node2D
## Pálya betöltése, a felül/alul logika és a bemenet kezelése.
## A szabály: egy zsinór akkor húzható ki, ha egyetlen még pályán lévő,
## magasabb rétegű zsinór sem keresztezi.

const BOARD_POS := Vector2(60, 220)
const BOARD_SIZE := Vector2(600, 800)
const BOARD_BG := Color("#FBF8F3")
const TEXT := Color("#5F5E5A")
const GRAB_RADIUS := 48.0     # mekkora körben lehet megfogni a fejet
const TENSION := 18.0         # ennyit enged egy lefogott zsinór
const PULL_OUT_RATIO := 0.3   # a hossz ekkora részénél elengedve kicsúszik

var levels: Array[String] = []
var level_index := 0
var ropes: Array[Rope] = []
var blockers := {}            # Rope -> Array[Rope] (ami rajta fekszik)
var grabbed: Rope = null
var leaving := 0
var busy := false
var load_token := 0

var board: Panel
var slots: Node2D
var title: Label
var done_label: Label


func _ready() -> void:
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
	board = Panel.new()
	board.position = BOARD_POS
	board.size = BOARD_SIZE
	board.clip_contents = true
	board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = BOARD_BG
	sb.set_corner_radius_all(36)
	board.add_theme_stylebox_override("panel", sb)
	add_child(board)

	slots = Node2D.new()
	board.add_child(slots)
	slots.draw.connect(_draw_slots)

	title = Label.new()
	title.position = Vector2(64, 112)
	title.add_theme_font_size_override("font_size", 40)
	title.add_theme_color_override("font_color", TEXT)
	add_child(title)

	var restart := Button.new()
	restart.text = "↺"
	restart.flat = true
	restart.position = Vector2(580, 96)
	restart.custom_minimum_size = Vector2(80, 80)
	restart.add_theme_font_size_override("font_size", 44)
	restart.add_theme_color_override("font_color", TEXT)
	restart.pressed.connect(func() -> void: _load_level(level_index))
	add_child(restart)

	done_label = Label.new()
	done_label.text = "Kész!"
	done_label.position = Vector2(0, 1060)
	done_label.size = Vector2(720, 80)
	done_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	done_label.add_theme_font_size_override("font_size", 48)
	done_label.add_theme_color_override("font_color", TEXT)
	done_label.visible = false
	add_child(done_label)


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

	if levels.is_empty():
		title.text = "Nincs pálya"
		return
	level_index = wrapi(i, 0, levels.size())
	var data = JSON.parse_string(FileAccess.get_file_as_string(levels[level_index]))
	if typeof(data) != TYPE_DICTIONARY:
		push_error("Hibás pályafájl: " + levels[level_index])
		return

	title.text = "%d. pálya" % (level_index + 1)
	var defs: Array = data.get("ropes", [])
	defs.sort_custom(func(a, b): return int(a.get("layer", 0)) < int(b.get("layer", 0)))
	for d in defs:
		var r := Rope.new()
		board.add_child(r)   # rétegsorrendben -> a felső szál rajzolódik később
		r.setup(d, BOARD_BG)
		r.removed.connect(_on_rope_removed)
		ropes.append(r)
	_compute_blockers()
	slots.queue_redraw()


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
	for b in blockers.get(r, []):
		if b in ropes:
			return false
	return true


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
			r.begin_drag()
			return


func _drag(p: Vector2) -> void:
	var r := grabbed
	var want := r.curve.get_closest_offset(p)
	if _is_free(r):
		r.slide = want
	else:
		# Lefogva: csak egy kicsit enged, aztán megfeszül.
		r.slide = TENSION * tanh(want / (TENSION * 2.0))
		if want > TENSION * 1.5:
			for b in blockers[r]:
				if b in ropes:
					b.flash()


func _release() -> void:
	if grabbed == null:
		return
	var r := grabbed
	grabbed = null
	if _is_free(r) and r.slide > r.length * PULL_OUT_RATIO:
		ropes.erase(r)
		leaving += 1
		r.pull_out()
		slots.queue_redraw()
	else:
		r.spring_back()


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


func _draw_slots() -> void:
	for r in ropes:
		slots.draw_circle(r.exit_point, 22.0, Color(r.color, 0.25))
