class_name Look
## Közös színek: sötét sci-fi panel, fém keret, neon szálak.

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
	## Fém foglalat világító maggal (a szál feje és a kivezető pont).
	ci.draw_circle(pos, r * 1.35, Color(color, 0.16))
	ci.draw_circle(pos, r * 1.08, METAL_DARK)
	ci.draw_circle(pos, r, METAL)
	ci.draw_arc(pos, r * 0.86, PI * 1.1, PI * 1.6, 12, METAL_LIGHT, 2.0, true)
	ci.draw_circle(pos, r * 0.66, SOCKET)
	ci.draw_circle(pos, r * 0.46, color.lerp(Color.WHITE, 0.15 + bright))
	ci.draw_circle(pos, r * 0.2, color.lerp(Color.WHITE, 0.75))
