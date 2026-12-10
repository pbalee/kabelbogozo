class_name Look
## Közös színek és kábel-kinézetek: sötét sci-fi panel, fém keret, neon kábelek.

const BG := Color("#0E171C")
const SIDE := Color("#0A1216")
const PANEL := Color("#111D23")
const GRID := Color("#182830")
const GRID_MAJOR := Color("#20353E")
const METAL := Color("#8C979E")
const METAL_LIGHT := Color("#C9D2D7")
const METAL_DARK := Color("#343D43")
const SOCKET := Color("#172126")
const CYAN := Color("#4FE3D6")
const TEXT := Color("#E6F4F3")

## Kábel-kinézetek: [textúra, fény színe]. A pályafájlban "skin": 1..15.
const SKINS := [
	["res://textures/cable_01.png", Color("#3FD8E0")],  # cián, csavart
	["res://textures/cable_02.png", Color("#7CFC3A")],  # zöld, tagolt
	["res://textures/cable_03.png", Color("#FF8A3D")],  # narancs, X-kötés
	["res://textures/cable_04.png", Color("#FF5FD2")],  # bíbor
	["res://textures/cable_05.png", Color("#4F8CFF")],  # kék, csavart
	["res://textures/cable_06.png", Color("#FACC15")],  # sárga, tagolt
	["res://textures/cable_07.png", Color("#A78BFA")],  # lila
	["res://textures/cable_08.png", Color("#FF4D4D")],  # piros
	["res://textures/cable_09.png", Color("#2EE6C5")],  # türkiz
	["res://textures/cable_10.png", Color("#A3E635")],  # lime
	["res://textures/cable_11.png", Color("#FFB020")],  # borostyán, szikrás
	["res://textures/cable_12.png", Color("#FF7F6A")],  # lazac
	["res://textures/cable_13.png", Color("#6D5BFF")],  # indigó
	["res://textures/cable_14.png", Color("#4AF2A1")],  # menta, csavart
	["res://textures/cable_15.png", Color("#E8C35A")],  # arany fonat
]


static func skin_for(data: Dictionary) -> int:
	## A "skin" mező (1-től számozva), ennek híján a "color"-hoz legközelebbi kinézet.
	if data.has("skin"):
		return clampi(int(data["skin"]) - 1, 0, SKINS.size() - 1)
	var c := Color(str(data.get("color", "#FF8A3D")))
	var best := 0
	var best_d := INF
	for i in SKINS.size():
		var s: Color = SKINS[i][1]
		var d := Vector3(c.r - s.r, c.g - s.g, c.b - s.b).length_squared()
		if d < best_d:
			best_d = d
			best = i
	return best


static func chamfer(r: Rect2, c: float) -> PackedVector2Array:
	## Levágott sarkú téglalap (a keret és a tábla alakja).
	var a := r.position
	var b := r.end
	return PackedVector2Array([
		Vector2(a.x + c, a.y), Vector2(b.x - c, a.y),
		Vector2(b.x, a.y + c), Vector2(b.x, b.y - c),
		Vector2(b.x - c, b.y), Vector2(a.x + c, b.y),
		Vector2(a.x, b.y - c), Vector2(a.x, a.y + c),
	])


static func socket(ci: CanvasItem, pos: Vector2, color: Color, r: float, bright := 0.0) -> void:
	## Fém foglalat világító maggal (a kábel feje és a kivezető pont).
	ci.draw_circle(pos, r * 1.35, Color(color, 0.16))
	ci.draw_circle(pos, r * 1.08, METAL_DARK)
	ci.draw_circle(pos, r, METAL)
	ci.draw_arc(pos, r * 0.86, PI * 1.1, PI * 1.6, 12, METAL_LIGHT, 2.0, true)
	ci.draw_circle(pos, r * 0.66, SOCKET)
	ci.draw_circle(pos, r * 0.46, color.lerp(Color.WHITE, 0.15 + bright))
	ci.draw_circle(pos, r * 0.2, color.lerp(Color.WHITE, 0.75))


static func ring(ci: CanvasItem, pos: Vector2, angle: float, r: float) -> void:
	## Fém gyűrű, ami két kábelt fog össze.
	ci.draw_circle(pos, r * 1.6, Color(CYAN, 0.10))
	ci.draw_set_transform(pos, angle, Vector2(1.0, 0.62))
	ci.draw_arc(Vector2.ZERO, r, 0.0, TAU, 32, METAL_DARK, r * 0.55, true)
	ci.draw_arc(Vector2.ZERO, r, 0.0, TAU, 32, METAL, r * 0.38, true)
	ci.draw_arc(Vector2.ZERO, r * 1.05, PI * 1.05, PI * 1.75, 12, METAL_LIGHT, r * 0.12, true)
	ci.draw_set_transform(Vector2.ZERO)
