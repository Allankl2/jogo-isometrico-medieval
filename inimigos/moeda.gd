extends Node2D
## Moeda de ouro no chao (desenhada em codigo: losango dourado com brilho piscando).
## Quem cuida de pegar e de sumir e o gerador de goblins.

const COR := Color("f2c14e")
const COR_SOMBRA := Color("b8862b")
const COR_CONTORNO := Color(0.118, 0.078, 0.059)
const COR_BRILHO := Color(1, 1, 0.9)
const PISCA := 0.6  ## s por piscada do brilho

var pos_mapa := Vector2.ZERO
var nasceu := 0.0   ## relogio do gerador quando caiu
var _t := 0.0


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var c := Vector2(0, -3)
	var forma := PackedVector2Array([c + Vector2(0, -3), c + Vector2(3, 0), c + Vector2(0, 3), c + Vector2(-3, 0)])
	draw_colored_polygon(PackedVector2Array([c + Vector2(-2, 3), c + Vector2(2, 3), c + Vector2(0, 4)]),
		Color(0, 0, 0, 0.25))
	draw_colored_polygon(forma, COR)
	draw_colored_polygon(PackedVector2Array([c, c + Vector2(3, 0), c + Vector2(0, 3)]), COR_SOMBRA)
	forma.append(forma[0])
	draw_polyline(forma, COR_CONTORNO, 1.0)
	if fmod(_t, PISCA) < PISCA * 0.35:
		draw_rect(Rect2(c + Vector2(-1, -2), Vector2(1, 1)), COR_BRILHO)
