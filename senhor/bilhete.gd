extends Node2D
## Lote L1: o bilhete que o senhor da floresta deixa no chao quando o jogador funda a vila antes
## dos 3 dias. Desenho provisorio em codigo (um papel pequeno) ate ter a arte: ver assets/LISTA.md.
## Quem poe, tira e le e o senhor/acampamento.gd.

const TAMANHO := Vector2(12, 9)          ## px do papel (provisorio)
const COR_PAPEL := Color(0.93, 0.88, 0.74)
const COR_LINHA := Color(0.45, 0.36, 0.25)

var casa := Vector2i.ZERO  ## casa do mundo onde ele esta


func _draw() -> void:
	var r := Rect2(-TAMANHO / 2.0, TAMANHO)
	draw_rect(r, COR_PAPEL)
	draw_rect(r, COR_LINHA, false, 1.0)
	for i in 2:
		var y := r.position.y + 3.0 + 3.0 * i
		draw_line(Vector2(r.position.x + 2.0, y), Vector2(r.end.x - 2.0, y), COR_LINHA, 1.0)
