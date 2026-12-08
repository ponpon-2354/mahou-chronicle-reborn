extends Control
# One stat change in battle (slice 3.55): a coloured tile with the stat's picture, ▲ or ▼, and the amount.

const SIZE := Vector2(26, 18)
const TILES := {"attack": Color(0.62, 0.30, 0.12), "defense": Color(0.14, 0.32, 0.68), "mdef": Color(0.44, 0.20, 0.62),
	"speed": Color(0.06, 0.44, 0.46), "magic": Color(0.22, 0.20, 0.50), "poison": Color(0.36, 0.10, 0.48)}
const INK := {"W": Color(0.96, 0.96, 1.0), "G": Color(0.62, 0.66, 0.76), "Y": Color(1.0, 0.86, 0.28), "C": Color(0.55, 0.92, 1.0), "V": Color(0.82, 0.55, 1.0), "D": Color(0.45, 0.16, 0.62)}
const UP := Color(0.35, 1.0, 0.35)
const DOWN := Color(1.0, 0.22, 0.18)
# 12x12 pictures, one letter a pixel: sword, shield, barrier (a ring around a star), wing, star
const ART := {
	"attack": ["..........WW", ".........WWG", "........WWG.", ".......WWG..", "......WWG...", ".Y...WWG....", ".YY.WWG.....", "..YYWG......", "...YY.......", "..YYYY......", ".YY..YY.....", "YY..........",],
	"defense": ["WWWWWWWWWWWW", "WGGGGWWGGGGW", "WGGGGWWGGGGW", "WGGGGWWGGGGW", "WWWWWWWWWWWW", "WGGGGWWGGGGW", "WGGGGWWGGGGW", ".WGGGWWGGGW.", ".WGGGWWGGGW.", "..WGGWWGGW..", "...WGWWGW...", ".....WW.....",],
	"mdef": ["...CCCCCC...", "..C......C..", ".C...YY...C.", "C....YY....C", "C..YYYYYY..C", "C...YYYY...C", "C...YYYY...C", "C..YY..YY..C", "C..........C", ".C........C.", "..C......C..", "...CCCCCC...",],
	"speed": [".........WWW", "......WWWWWW", "...WWWWWWWW.", ".WWWWGGGWW..", "WWWGGWWWW...", ".GGWWWWWW...", "..WWGGGW....", ".WGGWWW.....", "..WWWW......", "..GWW.......", "...W........", "............",],
	"poison": [".....VV.....", ".....VV.....", "....VDDV....", "...VDDDDV...", "..VDDDDDDV..", "..VDVVVDDV..", ".VDDDDDDDDV.", ".VDDVDDDDDV.", ".VDDDDDDDDV.", "..VDDDDDDV..", "...VVVVVV...", "............",],
	"magic": [".....YY.....", ".....YY.....", "....YYYY....", "....YWWY....", "YYYYYWWYYYYY", ".YYYWWWWYYY.", "..YYYWWYYY..", "...YYYYYY...", "..YYYYYYYY..", "..YYY..YYY..", ".YY......YY.", "............",],
}

var stat := "attack"
var raised := true
var amount := ""

func _init(p_stat := "attack", p_raised := true, p_amount := "") -> void:
	stat = p_stat
	raised = p_raised
	amount = p_amount
	custom_minimum_size = SIZE
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	draw_rect(Rect2(0, 0, 18, 18), Color.BLACK)
	draw_rect(Rect2(1, 1, 16, 16), TILES.get(stat, Color.GRAY))
	var rows: Array = ART.get(stat, [])
	for y in range(rows.size()):
		var row: String = rows[y]
		for x in range(row.length()):
			if INK.has(row[x]): draw_rect(Rect2(2 + x, 2 + y, 1, 1), INK[row[x]])
	if stat == "poison": return # a state, not a stage: no arrow, no number
	# The shape tells up from down as well as the colour does.
	# Drawn a row of pixels at a time: a black edge first, then the colour.
	for edge in [true, false]:
		for i in range(5):
			var wide := 1 + 2 * (i if raised else 4 - i)
			var line := Rect2(21 - wide / 2, 1 + i, wide, 1)
			draw_rect(line.grow(1) if edge else line, Color.BLACK if edge else (UP if raised else DOWN))
	var font := get_theme_font("font", "Label")
	var at := Vector2(SIZE.x - font.get_string_size(amount, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x, SIZE.y)
	draw_string_outline(font, at, amount, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, 2, Color.BLACK)
	draw_string(font, at, amount, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color.WHITE)
